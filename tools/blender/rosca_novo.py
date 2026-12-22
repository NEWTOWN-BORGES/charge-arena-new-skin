"""ROSCA novo: o velho engenheiro da oficina, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/rosca_novo.py estudio <pasta> [vistas]   # frente, três quartos, lado e costas
    python3 tools/blender/rosca_novo.py braco <pasta> [t...]       # a mão a transformar-se na minigun
    python3 tools/blender/rosca_novo.py perto <pasta> [nomes]      # grandes planos
    python3 tools/blender/rosca_novo.py escala <pasta>             # BROTO novo, ROSCA novo e BIT novo
    python3 tools/blender/rosca_novo.py sentinela <pasta>          # a ultimate: a minigun montada no chão
    python3 tools/blender/rosca_novo.py blend <saída.blend>
(BROTO_RAPIDO=0.5 e BROTO_AMOSTRAS=12 para provas rápidas.)

É velho, rezingão e sabichão, mas boa pessoa: anda curvado (vê-se de lado: as costas em corcunda, a
barriga no fato-macaco e a cabeça para a frente), tem óculos redondos, sobrancelhas carregadas e um
bigode de escova de aço. Tem 1,88 m com o capacete; o BIT tem 2,0 m e o BROTO 1,46 m.

O tema dele são as roscas: o pescoço é um parafuso, as vértebras são porcas enfiadas num varão, os
braços e as pernas têm varões roscados e porcas de orelhas. As ancas são só dele: uma porca-mestra
deitada, atravessada por um parafuso com porcas-castelo e troço, onde as coxas se penduram por molas.

A minigun: as cascas do antebraço afastam-se, a porca do pulso abre-se em seis cunhas, a mão recolhe
para dentro, os seis canos avançam a rodar como um parafuso e juntam-se, e as cunhas fecham atrás.
Às costas leva uma sentinela dobrada, com a segunda minigun, e o tubo das plantas.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import os
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as rk  # noqa: E402
import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
from bit_novo import S, T, axle_end, ball, bolt, clamp, dome, grommet, hose, limb, mirror  # noqa: E402
from broto_novo import Body, band, ease, gear, leaf, lerp, on_body, oval, round_edge, shell, skin, solid, stem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, mtube, plane, rod, serial, sub  # noqa: E402

PALETTE = {
    "shell": "2f6aa8", "trim": "ffc21a", "dark": "1c2530", "metal": "aab3bb", "rubber": "101922", "screen": "07141c",
    "glow": "ffb21a", "team": "72ddc6", "hazard": "ffc21a", "label": "efe8d8", "rust": "8a5530",
}

HIP = Vector((0.112, 0.900, 0.008))
KNEE = Vector((0.124, 0.500, -0.016))
ANKLE = Vector((0.132, 0.112, 0.022))
SHOULDER = Vector((0.258, 1.366, 0.034))
ELBOW = Vector((0.312, 1.100, 0.056))
WRIST = Vector((0.346, 0.846, -0.012))
TOE_OUT = 10.0
HAND = 1.10             # as mãos grandes, de quem trabalhou a vida toda
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}


# ======================================================================================
# Roscas e porcas
# ======================================================================================
def thread(p, role, m, radius, length, pitch=0.014, segs=14):
    """Varão roscado ao longo do Y local de `m` (centrado): o filete é mesmo uma hélice."""
    n, half = bn._lod(segs, 8), length / 2
    rows = int(math.ceil(2 * length / pitch)) + 6
    bm = bmesh.new()
    grid = []
    for j in range(rows):
        r = radius if j % 2 == 0 else radius - pitch * 0.42
        grid.append([bm.verts.new((r * math.cos(i / n * math.tau), min(half, max(-half, -half + (j / 2 + i / n - 1) * pitch)),
                                   r * math.sin(i / n * math.tau))) for i in range(n)])
    for j in range(rows - 3):
        for i in range(n):
            b, c = (grid[j][i + 1], grid[j + 1][i + 1]) if i < n - 1 else (grid[j + 2][0], grid[j + 3][0])
            four = (grid[j][i], b, c, grid[j + 1][i])
            if len({round(v.co.y, 6) for v in four}) > 1:
                bm.faces.new(four)
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def nut(p, role, m, radius, height, turn=0.0):
    """Porca sextavada no eixo Y local, de arestas quebradas."""
    mtube(p, role, sub(m, rot=(0, turn, 0)), radius, height, 6, bevel=min(0.0040, height * 0.16))


def castle(p, role, m, radius, height):
    """Porca-castelo (as seis ameias por onde passa o troço), a sair para o +Y local."""
    nut(p, role, m, radius, height)
    for k in range(6):
        mbox(p, role, sub(m, rot=(0, 60 * k + 30, 0)) @ T(radius * 0.60, height / 2 + 0.005, 0), (radius * 0.36, 0.013, radius * 0.42), 0.0020, 1)


def wing(p, m, size=1.0):
    """Porca de orelhas no eixo Y local."""
    k = size
    mtube(p, "metal", sub(m, 0, 0.007 * k, 0), 0.0175 * k, 0.016 * k, 18, radius2=0.0140 * k, bevel=0.002)
    ear_ = [(0.010, 0.000), (0.026, 0.004), (0.043, 0.016), (0.047, 0.030), (0.040, 0.041), (0.027, 0.040), (0.015, 0.026), (0.008, 0.014)]
    for s in (-1, 1):
        bn.prism(p, "metal", m @ Matrix.Scale(k, 4), [(s * u, v) for u, v in (ear_ if s > 0 else reversed(ear_))], 0.0090, 0.0020)


def spring(p, role, m, radius, wire, length, turns):
    """Mola helicoidal ao longo do Y local."""
    n = int(turns * 8)
    hose(p, [at(m, radius * math.cos(k / 8 * math.tau), -length / 2 + length * k / n, radius * math.sin(k / 8 * math.tau)) for k in range(n + 1)],
         wire, role, 7, 0.05)


# ======================================================================================
# Ancas (só dele): a porca-mestra e o cinto de ferramentas
# ======================================================================================
BELT = Body([(0.944, 0, 0.004, 0.166, 0.162, 0.134), (0.968, 0, 0.002, 0.172, 0.170, 0.138), (0.992, 0, 0.000, 0.176, 0.176, 0.142)], 2.3)


def pelvis(p):
    centre = Vector((0, 0.934, 0.014))
    nut(p, "metal", T(*centre), 0.104, 0.052)
    for y in (0.0300, -0.0300):
        mtube(p, "dark", T(*(centre + Vector((0, y, 0)))), 0.112, 0.0085, 34, bevel=0.002)
    mring(p, "trim", T(*(centre + Vector((0, 0.0350, 0)))), 0.086, 0.0050, 34, 8)
    # O parafuso que atravessa a anca: rosca à vista, anilha, porca-castelo e troço.
    mbox(p, "dark", T(0, 0.892, 0.010), (0.118, 0.070, 0.104), 0.022, 3)
    thread(p, "metal", T(0, HIP.y, HIP.z) @ Matrix.Rotation(math.radians(90), 4, "Z"), 0.0200, 0.410, 0.0150)
    for s in (-1, 1):
        ax = frame((0, HIP.y, HIP.z), (s, 0, 0))
        mtube(p, "metal", sub(ax, 0, 0.0640, 0), 0.0410, 0.0070, 26, bevel=0.0016)
        mtube(p, "dark", sub(ax, 0, 0.1600, 0), 0.0560, 0.0070, 30, bevel=0.0016)
        mtube(p, "metal", sub(ax, 0, 0.1665, 0), 0.0510, 0.0070, 30, bevel=0.0016)
        castle(p, "trim", sub(ax, 0, 0.1830, 0), 0.0450, 0.0250)
        rod(p, "metal", at(ax, 0, 0.2000, -0.048), at(ax, 0, 0.2000, 0.044), 0.0042, 8)
        rod(p, "metal", at(ax, 0, 0.2000, 0.044), at(ax, 0, 0.2110, 0.052), 0.0042, 8)
        mring(p, "metal", frame(at(ax, 0, 0.2000, -0.056), (1, 0, 0) if s > 0 else (-1, 0, 0)), 0.0085, 0.0032, 12, 6)
        # O alojamento da mola: um copo escuro de cada lado do bloco.
        mtube(p, "dark", T(s * 0.050, 0.862, 0.010), 0.0230, 0.026, 18, bevel=0.003)
    # A pala da frente do fato-macaco, com a costura e dois rebites.
    front = lambda x, y: Vector((0.072 * x, 0.876 + 0.058 * y - 0.010 * abs(x) ** 2, -0.058 - 0.012 * (1 - x * x) - 0.010 * y))
    oval(p, "shell", ID, front, (0, 0, -1), round_edge(3.6), 0.012, 0.0035, 40, 5)
    stem(p, "dark", [front(0, 0.92) + Vector((0, 0, -0.0004)), front(0, 0.0) + Vector((0, 0, -0.0004)), front(0, -0.80) + Vector((0, 0, -0.0004))], 0.0016, 0.0012, 6)
    for s in (-1, 1):
        bolt(p, front(s * 0.72, 0.55), (0, 0, -1), 0.0052)
    back = lambda x, y: Vector((0.076 * x, 0.880 + 0.056 * y, 0.074 + 0.018 * (1 - x * x) * (1 - 0.3 * y)))
    oval(p, "shell", ID, back, (0, 0, 1), round_edge(3.2), 0.012, 0.0035, 40, 5)
    belt(p)


def pouch(p, m, w, h, d, tools=()):
    """Bolsa de couro: fundo redondo, aba com botão e as ferramentas a espreitar (`m`: Z para fora)."""
    mbox(p, "rust", sub(m, 0, -h / 2, d / 2), (w, h, d), min(w, d) * 0.30, 3)
    mbox(p, "rust", sub(m, 0, -h * 0.20, d * 0.54), (w * 1.08, h * 0.44, d * 1.02), min(w, d) * 0.26, 3)
    mtube(p, "metal", frame(at(m, 0, -h * 0.32, d * 1.055), m.to_3x3() @ Vector((0, 0, 1))), 0.0062, 0.0040, 14, bevel=0.001)
    for u, role, kind in tools:
        q = at(m, u * w, h * 0.02, d * 0.40)
        up = m.to_3x3() @ Vector((u * 0.35, 1, -0.05))
        if kind == "chave":
            rod(p, role, q, q + up * 0.040, 0.0052, 8)
            nut(p, role, frame(q + up * 0.047, up.cross(m.to_3x3() @ Vector((1, 0, 0)))), 0.0150, 0.0075)
        elif kind == "fenda":
            rod(p, role, q, q + up * 0.046, 0.0085, 12)
            mtube(p, "metal", frame(q + up * 0.048, up), 0.0060, 0.006, 10)
        else:
            rod(p, "metal", q, q + up * 0.030, 0.0050, 8)
            nut(p, role, frame(q + up * 0.032, up), 0.0110, 0.0080)


def belt(p):
    """O cinto de couro com a fivela e o que lá anda pendurado: a fita métrica, duas bolsas, o
    martelo, a argola das porcas e a caneca do café."""
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "rust", ID, BELT, (a, b), (0.9500, 0.9860), 0.0, 0.009, 0.0030, 26, 2)
    hang = lambda deg, y, lift=0.002: (lambda q, n: frame(q, (0, 1, 0), n))(*on_body(ID, BELT, deg, y, lift))
    m = hang(-90, 0.968)
    for w, h, role, d in ((0.060, 0.046, "metal", 0.0055), (0.042, 0.029, "dark", 0.0070)):
        mbox(p, role, sub(m, 0, 0, d / 2), (w, h, d), 0.005, 2)
    nut(p, "trim", frame(at(m, 0, 0, 0.0082), m.to_3x3() @ Vector((0, 0, 1))), 0.0125, 0.0050)
    # A fita métrica, com a ponta de fora.
    m = hang(-40, 0.972)
    c = frame(at(m, 0, -0.030, 0.018), m.to_3x3() @ Vector((0, 0, 1)), m.to_3x3() @ Vector((0, 1, 0)))
    mbox(p, "trim", sub(m, 0, -0.030, 0.017), (0.056, 0.058, 0.031), 0.012, 3)
    mtube(p, "dark", sub(c, 0, 0.0150, 0), 0.0215, 0.0040, 26, bevel=0.001)
    mtube(p, "metal", sub(c, 0, 0.0175, 0), 0.0085, 0.0030, 16)
    mbox(p, "label", sub(m, 0.026, -0.064, 0.012), (0.0030, 0.026, 0.017), 0.0008, 1)
    mbox(p, "metal", sub(m, 0.026, -0.078, 0.010), (0.0060, 0.0030, 0.019), 0.0006, 1)
    pouch(p, hang(-140, 0.976), 0.070, 0.082, 0.036, ((-0.26, "trim", "parafuso"), (0.05, "metal", "parafuso"), (0.32, "metal", "parafuso")))
    pouch(p, hang(118, 0.980), 0.082, 0.100, 0.040, ((-0.28, "metal", "chave"), (0.02, "hazard", "fenda"), (0.30, "metal", "chave")))
    # O martelo, na argola do lado esquerdo.
    m = hang(163, 0.966)
    mring(p, "metal", sub(m, 0, -0.022, 0.016), 0.0165, 0.0032, 18, 6)
    rod(p, "rust", at(m, 0, 0.014, 0.017), at(m, 0, -0.150, 0.020), 0.0088, 12)
    head = sub(m, 0, 0.026, 0.017)
    mbox(p, "metal", head, (0.030, 0.026, 0.026), 0.004, 2)
    mtube(p, "metal", sub(head, 0.030, 0, 0, rot=(0, 0, 90)), 0.0160, 0.030, 16, bevel=0.003)
    for w in (-0.007, 0.007):
        stem(p, "metal", [at(head, -0.012, 0.004, w), at(head, -0.034, 0.002, w * 1.3), at(head, -0.052, -0.012, w * 1.6)], 0.0075, 0.0025, 8)
    # A argola com porcas enfiadas, do lado direito.
    m = hang(8, 0.962)
    mring(p, "metal", sub(m, 0, -0.030, 0.012, rot=(90, 0, 0)), 0.0230, 0.0026, 24, 6)
    for k, r in enumerate((0.0125, 0.0100, 0.0135, 0.0095)):
        a = math.radians(-138 + 30 * k)
        q = at(m, 0.0230 * math.cos(a), -0.030 + 0.0230 * math.sin(a), 0.012)
        nut(p, ("metal", "trim", "metal", "trim")[k], frame(q, m.to_3x3() @ Vector((-math.sin(a), math.cos(a), 0))), r, 0.0075)
    # A caneca do café, já com a esmalte lascado.
    m = hang(62, 0.962)
    cup = sub(m, 0, -0.046, 0.036)
    lathe(p, "label", cup, [(0.0, -0.030), (0.0265, -0.030), (0.0290, -0.026), (0.0300, 0.028), (0.0282, 0.029), (0.0265, -0.020), (0.0, -0.022)], 28)
    mring(p, "shell", sub(cup, 0, 0.0285, 0), 0.0292, 0.0020, 28, 6)
    mtube(p, "rust", sub(cup, 0, 0.012, 0), 0.0270, 0.002, 22)
    stem(p, "label", [at(cup, 0, 0.018, -0.029), at(cup, 0, 0.020, -0.042), at(cup, 0, -0.004, -0.045), at(cup, 0, -0.016, -0.029)], 0.0042, 0.0042, 8)


# ======================================================================================
# Coluna e tronco: as costas curvadas e a barriga no fato-macaco
# ======================================================================================
TRUNK = Body([
    (1.006, 0, -0.006, 0.158, 0.146, 0.104), (1.042, 0, -0.018, 0.188, 0.178, 0.112), (1.090, 0, -0.024, 0.207, 0.202, 0.122),
    (1.140, 0, -0.020, 0.213, 0.208, 0.140), (1.200, 0, -0.004, 0.210, 0.200, 0.168), (1.260, 0, 0.016, 0.205, 0.184, 0.192),
    (1.320, 0, 0.040, 0.201, 0.166, 0.200), (1.375, 0, 0.060, 0.190, 0.144, 0.184), (1.418, 0, 0.066, 0.158, 0.114, 0.146),
    (1.448, 0, 0.064, 0.104, 0.080, 0.094)], 2.35)
NECK = [Vector((0, 1.428, 0.054)), Vector((0, 1.550, -0.056))]
GAP = (68, 112)         # a abertura das costas, por onde se vê a coluna


def spine(p):
    """A coluna de porcas no varão, da bacia à nuca, na abertura das costas."""
    y0, y1, n = 1.000, 1.415, 11
    row = lambda y: Vector((0, y, TRUNK.row(max(1.006, y))[1] + TRUNK.row(max(1.006, y))[4] - 0.024))
    pts = [Vector((0, 0.952, 0.076))] + [row(lerp(y0, y1, k / (n - 1))) for k in range(n)]
    hose(p, pts, 0.0110, "metal", 10, 0.02)
    for k in range(1, len(pts)):
        up = pts[min(len(pts) - 1, k + 1)] - pts[k - 1]
        m = frame(pts[k], up, (0, 0, 1))
        big = 1.0 - 0.16 * abs(k - 6) / 6
        nut(p, "metal" if k % 3 else "trim", m, 0.0300 * big, 0.0215, 30)
        mtube(p, "dark", sub(m, 0, 0.0150, 0), 0.0250 * big, 0.0060, 18, bevel=0.001)


def waist(p):
    thread(p, "metal", T(0, 0.990, 0.016), 0.0560, 0.075, 0.0190, 22)
    mtube(p, "dark", T(0, 1.020, 0.010), 0.128, 0.030, 34, radius2=0.140, bevel=0.004)


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0095, nu=44, nv=18)
    # O fato-macaco em três cintas, com as duas faixas refletoras; aberto atrás, pela coluna.
    a, b = GAP
    for lo, hi in ((1.012, 1.1010), (1.1215, 1.2060), (1.2265, 1.4300)):
        for d0, d1 in ((-89.4, a), (b, 269.4)):
            shell(p, "shell", ID, TRUNK, (d0, d1), (lo, hi), nu=18, nv=8 if hi - lo > 0.1 else 5)
    for y in (1.1112, 1.2162):
        for d0, d1 in ((-89.7, a - 1), (b + 1, 269.7)):
            shell(p, "trim", ID, TRUNK, (d0, d1), (y - 0.0085, y + 0.0085), 0.0032, 0.010, 0.0030, 26, 2)
    for d in (a - 1.5, b + 1.5):        # o debrum da abertura, com ilhós
        for y in (1.045, 1.160, 1.265, 1.330, 1.392):
            q, n = on_body(ID, TRUNK, d - math.copysign(5, 90 - d), y)
            mtube(p, "metal", frame(q, n), 0.0066, 0.0040, 12, bevel=0.001)
    spine(p)
    # O peitilho, com debrum amarelo e o bolso das ferramentas finas.
    bib = lambda x, y, lift=0.0060: TRUNK.point(-90 + 37 * x * (1 - 0.10 * y), 1.306 + 0.066 * y, lift)
    oval(p, "trim", ID, lambda x, y: bib(x * 1.045, y * 1.075, 0.0030), Vector((0, 1.3, 0)), round_edge(5.0), 0.007, 0.0022, 60, 5)
    oval(p, "shell", ID, bib, Vector((0, 1.3, 0)), round_edge(5.0), 0.008, 0.0026, 60, 5)
    watch(p, bib(0.0, 0.10, 0.0072))
    pocket = lambda x, y: bib(-0.60 + 0.26 * x, -0.12 + 0.60 * y, 0.0100)
    oval(p, "shell", ID, pocket, Vector((0, 1.3, 0)), round_edge(4.5), 0.006, 0.0022, 36, 3)
    for x, role, r, up in ((-0.45, "metal", 0.0050, 0.036), (0.05, "trim", 0.0058, 0.030), (0.52, "dark", 0.0044, 0.040)):
        q = pocket(x, 0.75) + Vector((0, 0, 0.004))
        rod(p, role, q, q + Vector((0, up, 0.010)), r, 8)
    q = bib(0.66, 0.30, 0.0066)
    serial(p, plane(q, TRUNK.normal(-66, 1.32), (-1, 0, 0)), "05", 0.032, "trim", 0.0016)
    # As alças de couro: do peitilho por cima dos ombros até às costas, cruzadas atrás.
    for s in (-1, 1):
        pts = [bib(s * 0.80, 0.55, 0.012), TRUNK.point(-90 + s * 34, 1.392, 0.010), TRUNK.point(-90 + s * 42, 1.424, 0.010)]
        pts += [Vector((s * 0.104, 1.449, 0.062))]
        pts += [TRUNK.point(90 - s * 46, 1.424, 0.010), TRUNK.point(90 - s * 38, 1.375, 0.011), TRUNK.point(90 - s * 31, 1.300, 0.012),
                TRUNK.point(90 - s * 27, 1.215, 0.013)]
        path = []
        ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
        for i in range(1, len(ext) - 2):
            path += [bn._catmull(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], k / 4) for k in range(4)]
        path.append(pts[-1])
        normals = [(q - Vector((0, min(q.y, 1.36), 0.030))).normalized() for q in path]
        band(p, "rust", path, normals, 0.034, 0.0065)
        m = frame(path[1] + normals[1] * 0.0070, path[0] - path[2], normals[1])
        mbox(p, "metal", m, (0.044, 0.036, 0.0050), 0.004, 2)
        mbox(p, "dark", sub(m, 0, 0, 0.0014), (0.030, 0.022, 0.0050), 0.003, 1)
        nut(p, "metal", frame(path[0] + normals[0] * 0.0080, normals[0]), 0.0110, 0.0060)
        nut(p, "metal", frame(path[-1] + normals[-1] * 0.0080, normals[-1]), 0.0110, 0.0060)
    # Respiros de lado e o colarinho de aço com parafusos.
    for s in (-1, 1):
        for k in range(3):
            y = 1.262 + 0.022 * k
            seam_ = [TRUNK.point(d if s > 0 else 180 - d, y, 0.0004) for d in (-16, -5, 6, 17)]
            hose(p, seam_, 0.0038, "dark", 6)
    collar = frame((0, 1.440, 0.054), NECK[1] - NECK[0], (0, 0, 1))
    mtube(p, "metal", collar, 0.0900, 0.026, 34, radius2=0.076, bevel=0.004)
    mtube(p, "dark", sub(collar, 0, 0.0130, 0), 0.066, 0.010, 30, bevel=0.002)
    for k in range(6):
        t = math.radians(60 * k + 30)
        bolt(p, at(collar, 0.0745 * math.cos(t), 0.0140, 0.0745 * math.sin(t)), collar.to_3x3() @ Vector((0, 1, 0)), 0.0056)


def watch(p, q):
    """O núcleo: o relógio de bolso da Oficina do Relógio, aberto no peito, com a corrente."""
    n = TRUNK.normal(-90, 1.312)
    m = frame(q, n, (0, 1, 0))          # Y para fora, Z para cima
    mtube(p, "metal", sub(m, 0, 0.0040, 0), 0.0400, 0.014, 36, bevel=0.004)
    mring(p, "trim", sub(m, 0, 0.0108, 0), 0.0345, 0.0040, 36, 8)
    mtube(p, "glow", sub(m, 0, 0.0092, 0), 0.0320, 0.0050, 34)
    for k in range(12):
        a = math.radians(30 * k)
        mbox(p, "dark", sub(m, 0, 0.0122, 0, rot=(0, 30 * k, 0)) @ T(0.0268, 0, 0), (0.0070 if k % 3 == 0 else 0.0040, 0.0016, 0.0024), 0.0, 1)
    for deg, ln, w in ((-38, 0.0225, 0.0034), (52, 0.0165, 0.0046)):
        mbox(p, "dark", sub(m, 0, 0.0136, 0, rot=(0, deg, 0)) @ T(ln / 2 - 0.003, 0, 0), (ln, 0.0016, w), 0.0, 1)
    mtube(p, "metal", sub(m, 0, 0.0145, 0), 0.0036, 0.0030, 10)
    crown = sub(m, 0, 0.0040, 0.0440, rot=(90, 0, 0))
    mtube(p, "metal", crown, 0.0085, 0.012, 14, bevel=0.0015)
    mring(p, "metal", sub(m, 0, 0.0040, 0.0590), 0.0100, 0.0026, 18, 6)
    # A corrente vai da argola ao botão da alça direita.
    a, b = at(m, 0.004, 0.0065, 0.0680), TRUNK.point(-59, 1.350, 0.017)
    links = 9
    for k in range(links):
        t = (k + 0.5) / links
        c = a.lerp(b, t) + Vector((0, -0.030 * math.sin(math.pi * t), -0.004 * math.sin(math.pi * t)))
        c2 = a.lerp(b, t + 0.02) + Vector((0, -0.030 * math.sin(math.pi * (t + 0.02)), -0.004 * math.sin(math.pi * t)))
        mring(p, "metal", frame(c, (0, 0, 1) if k % 2 else (0, 1, 0.3), c2 - c), 0.0052, 0.0016, 10, 5)


def neck(p):
    d = NECK[1] - NECK[0]
    m = frame((NECK[0] + NECK[1]) / 2, d, (0, 0, 1))
    thread(p, "metal", m, 0.0400, d.length + 0.030, 0.0165, 20)
    nut(p, "trim", sub(m, 0, -0.012, 0), 0.0620, 0.024, 15)
    mtube(p, "dark", sub(m, 0, 0.0080, 0), 0.0520, 0.008, 26, bevel=0.0015)
    nut(p, "metal", sub(m, 0, 0.046, 0), 0.0560, 0.018, 40)


# ======================================================================================
# Cabeça: capacete, óculos de avô, sobrancelhas e bigode
# ======================================================================================
HEAD = Body([
    (1.530, 0, -0.072, 0.092, 0.092, 0.078), (1.546, 0, -0.074, 0.122, 0.121, 0.102), (1.580, 0, -0.076, 0.141, 0.138, 0.120),
    (1.640, 0, -0.076, 0.148, 0.145, 0.128), (1.700, 0, -0.076, 0.146, 0.143, 0.128), (1.742, 0, -0.076, 0.138, 0.135, 0.122)], 2.9)
LENS = Vector((0.0660, 1.6500, -0.2300))
LENS_R = 0.0500
HAT = Vector((0, 1.738, -0.068))
HAT_A, HAT_H, HAT_F, HAT_B = 0.176, 0.146, 0.188, 0.180
FACE_W, FACE_H = 2 * (LENS.x + LENS_R), 2 * LENS_R


def hat(deg, el, lift=0.0):
    """Superfície do capacete: `deg` à volta (-90 = frente) e `el` a subir (90 = cimo)."""
    c, s, e = math.cos(math.radians(deg)), math.sin(math.radians(deg)), math.radians(el)
    b = HAT_F if s < 0 else HAT_B
    q = Vector((HAT_A * c * math.cos(e), HAT_H * math.sin(e) ** 0.94, b * s * math.cos(e)))
    n = Vector((q.x / HAT_A ** 2, q.y / HAT_H ** 2, q.z / b ** 2))
    return HAT + q + (n.normalized() * lift if lift and n.length > 0 else Vector())


def lenses(p, role="face"):
    """Os dois vidros redondos, com as UV do retângulo à volta deles (como nos ecrãs do kit)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n, rings, where, faces = 36, 4, {}, []
    for s in (-1, 1):
        rows = []
        for j in range(rings):
            r = LENS_R * (1 - j / rings)
            row = []
            for i in range(n):
                x, y = s * LENS.x + r * math.cos(i / n * math.tau), r * math.sin(i / n * math.tau)
                v = bm.verts.new((x, LENS.y + y, LENS.z - 0.0110 * (1 - (r / LENS_R) ** 2)))
                where[v] = (x, y)
                row.append(v)
            rows.append(row)
        mid = bm.verts.new((s * LENS.x, LENS.y, LENS.z - 0.0110))
        where[mid] = (s * LENS.x, 0.0)
        for a, b in zip(rows, rows[1:]):
            faces += [bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n)]
        faces += [bm.faces.new((rows[-1][i], rows[-1][(i + 1) % n], mid)) for i in range(n)]
    for f in faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 - x / FACE_W, 0.5 + y / FACE_H)
    bm.normal_update()
    if faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    p.add(role, bm, ID)


def preview_eyes(p):
    """Só para os renders: os olhos a meia pálpebra (no jogo desenha-os o shader da cara)."""
    for s in (-1, 1):
        c = Vector((s * LENS.x, LENS.y - 0.004, LENS.z - 0.0118))
        arc = [(0.0225 * math.cos(math.radians(a)), 0.0225 * math.sin(math.radians(a))) for a in range(-200, 21, 14)]
        bn.prism(p, "glow", T(*c), arc, 0.0016, 0.0)
        ball(p, "dark", c + Vector((-0.004, -0.004, -0.0008)), 0.0072, 14)
        rod(p, "glow", c + Vector((-0.031, 0.0145, 0)), c + Vector((0.031, 0.0145, 0)), 0.0032, 8)


def head(p, face_role="face"):
    solid(p, "dark", ID, HEAD, lift=-0.0085, nu=40, nv=12)
    for a, b in ((-60, 89.5), (90.5, 240)):
        shell(p, "shell", ID, HEAD, (a, b), (1.578, 1.738), nu=18, nv=8)
    for a, b in ((-179.5, -90.5), (-89.5, -0.5), (0.5, 179.5)):      # o queixo, com a grelha
        shell(p, "shell", ID, HEAD, (a, b), (1.533, 1.574), 0.0014, nu=14, nv=4)
    shell(p, "shell", ID, HEAD, (-122, -58), (1.690, 1.738), 0.0010, nu=8, nv=3)
    for x in (-0.050, -0.017, 0.017, 0.050):
        z = HEAD.point(-90 + math.degrees(x / 0.13), 1.553)
        mbox(p, "dark", T(x, 1.552, z.z - 0.0010), (0.0100, 0.026, 0.0060), 0.003, 2)
    glasses(p, face_role)
    whiskers(p)
    helmet(p)
    # Os protetores de ouvidos: almofada, concha amarela e a haste até ao capacete.
    for s in (-1, 1):
        hub = frame((s * 0.1440, 1.6440, -0.066), (s, 0, 0), (0, 1, 0))
        mtube(p, "rubber", hub, 0.0540, 0.022, 30, bevel=0.006)
        mtube(p, "trim", sub(hub, 0, 0.0180, 0), 0.0500, 0.024, 30, radius2=0.0400, bevel=0.006)
        mtube(p, "dark", sub(hub, 0, 0.0305, 0), 0.0260, 0.006, 24, bevel=0.0015)
        nut(p, "metal", sub(hub, 0, 0.0350, 0), 0.0135, 0.0070)
        for w in (-0.012, 0.012):
            rod(p, "metal", at(hub, w, 0.016, 0.040), Vector((s * 0.163, 1.732, -0.066 + (w if s > 0 else -w))), 0.0034, 8)


def glasses(p, face_role):
    """Os óculos de avô: aros de aço grossos, a ponte, as hastes e a lupa de relojoeiro levantada."""
    for s in (-1, 1):
        m = frame((s * LENS.x, LENS.y, LENS.z), (0, 0, -1), (0, 1, 0))
        mtube(p, "dark", sub(m, 0, -0.0200, 0), LENS_R + 0.0045, 0.040, 36, radius2=LENS_R + 0.0030)
        mring(p, "metal", sub(m, 0, 0.0005, 0), LENS_R + 0.0030, 0.0062, 40, 10)
        for a in (28, 152, 270):
            q = at(m, (LENS_R + 0.0035) * math.cos(math.radians(a)), 0.0066, (LENS_R + 0.0035) * math.sin(math.radians(a)))
            mtube(p, "dark", frame(q, (0, 0, -1)), 0.0030, 0.0030, 8)
        temple = Vector((s * (LENS.x + LENS_R + 0.004), LENS.y + 0.010, LENS.z + 0.004))
        stem(p, "metal", [temple, Vector((s * 0.146, LENS.y + 0.012, -0.186)), Vector((s * 0.153, LENS.y + 0.006, -0.128))], 0.0050, 0.0042, 8)
    if face_role == "face":
        preview_eyes(p)
    lenses(p, face_role)
    gap = LENS.x - LENS_R - 0.004
    stem(p, "metal", [(-gap, LENS.y + 0.012, LENS.z), (0, LENS.y + 0.021, LENS.z - 0.004), (gap, LENS.y + 0.012, LENS.z)], 0.0056, 0.0056, 10)
    # A lupa: um aro amarelo numa haste, levantado por cima da lente direita.
    a, b = Vector((LENS.x + LENS_R + 0.004, LENS.y + 0.014, LENS.z - 0.004)), Vector((0.1420, 1.6990, -0.2480))
    ball(p, "metal", a, 0.0074, 12)
    rod(p, "metal", a, b, 0.0032, 8)
    m = frame(b + Vector((0.017, 0.017, -0.004)), (0.42, -0.18, -0.89), (0, 1, 0))
    mring(p, "trim", m, 0.0235, 0.0044, 28, 8)
    mtube(p, "team", m, 0.0215, 0.0026, 26)


def whiskers(p):
    """O nariz (uma porca cega), o bigode de escova de aço e as sobrancelhas carregadas."""
    m = frame((0, 1.6200, -0.2300), (0, -0.12, -1), (0, 1, 0))
    nut(p, "metal", m, 0.0235, 0.018)
    dome(p, "metal", sub(m, 0, 0.0080, 0), 0.0190, 0.020, 22)
    for s in (-1, 1):
        for k in range(6):
            t = k / 5       # de fora e de cima (0) para dentro e a cair (1)
            a = math.radians(lerp(22, 76, t))
            along = Vector((s * math.cos(a), -math.sin(a), lerp(0.20, -0.04, t)))
            base = Vector((s * lerp(0.010, 0.013, t), lerp(1.6120, 1.6030, t), lerp(-0.2300, -0.2390, t)))
            leaf(p, "label", base, along, (0, 0.30, -1.0), lerp(0.134, 0.066, t), lerp(0.036, 0.030, t), curl=lerp(46, 4, t), fold=0.16,
                 thick=0.0100, vein=None, widest=0.46, sharp=0.75)
        for k in range(5):
            t = k / 4       # de dentro (0) para fora (1): em baixo no meio, de rezingão
            base = Vector((s * lerp(0.014, 0.088, t), lerp(1.6920, 1.7100, t), lerp(-0.2600, -0.2440, t)))
            along = Vector((s * 0.90, lerp(0.66, 0.06, t), 0.16))
            leaf(p, "label", base, along, (0, 0.10, -1.0), lerp(0.058, 0.054, t), 0.034, curl=26, fold=0.20, thick=0.0110, vein=None, widest=0.42, sharp=0.70)


def helmet(p):
    """O capacete de obra: a calota com três nervuras, a aba, a lanterna com o fio até à bateria, o
    autocolante da roda dentada e o lápis na orelha."""
    solid(p, "dark", ID, Body([(1.722, 0, -0.072, 0.150, 0.150, 0.146), (1.748, 0, -0.070, 0.158, 0.168, 0.156)], 2.2), nu=36, nv=2)
    for a, b in ((-89.7, 89.7), (90.3, 269.7)):
        skin(p, "trim", ID, lambda s, t, a=a, b=b: hat(lerp(a, b, s), lerp(0.5, 88.0, t)), HAT, 0.008, 0.0024, 26, 11)

        def brim(s, t, a=a, b=b):
            d = lerp(a, b, s)
            out = lerp(-0.004, 0.026 + 0.020 * max(0.0, -math.sin(math.radians(d))) ** 2.0, t)
            c, sn = math.cos(math.radians(d)), math.sin(math.radians(d))
            return HAT + Vector(((HAT_A + out) * c, 0.002 - 0.013 * t ** 2, ((HAT_F if sn < 0 else HAT_B) + out) * sn))
        skin(p, "trim", ID, brim, (0, 1, 0), 0.0085, 0.0032, 30, 3)
    for x0, w, lift in ((0.0, 0.040, 0.0100), (-0.060, 0.020, 0.0070), (0.060, 0.020, 0.0070)):
        def ridge(s, t, x0=x0, w=w, lift=lift):
            f = math.radians(lerp(-74, 74, t))
            x = x0 * (1 - 0.18 * abs(math.sin(f))) + (s - 0.5) * w * (1 - 0.35 * abs(2 * t - 1) ** 3)
            k = math.sqrt(max(0.0, 1 - (x / HAT_A) ** 2))
            b = HAT_F if f < 0 else HAT_B
            q = Vector((x, HAT_H * k * math.cos(f), b * k * math.sin(f)))
            n = Vector((q.x / HAT_A ** 2, q.y / HAT_H ** 2, q.z / b ** 2)).normalized()
            return HAT + q + n * lift * min(1.0, 7 * (0.5 - abs(t - 0.5)) + 0.25)
        skin(p, "trim", ID, ridge, (0, 1, 0), 0.013, 0.0036, 5, 20)
    # A lanterna.
    q = hat(-90, 25, 0.010)
    n = Vector((0, 0.06, -1)).normalized()
    m = frame(q, n, (0, 1, 0))
    mbox(p, "dark", sub(m, 0, -0.004, -0.006), (0.050, 0.030, 0.066), 0.010, 2)
    mtube(p, "metal", sub(m, 0, 0.018, 0), 0.0370, 0.034, 32, radius2=0.0410, bevel=0.004)
    mring(p, "dark", sub(m, 0, 0.0345, 0), 0.0360, 0.0056, 32, 8)
    dome(p, "glow", sub(m, 0, 0.0325, 0), 0.0320, 0.010, 28)
    for s in (-1, 1):
        nut(p, "metal", frame(at(m, s * 0.0420, 0.012, 0), n.cross(Vector((0, 1, 0))) * -s), 0.0088, 0.0060)
    # O fio, por cima do capacete, até à bateria de trás.
    path = [hat(-74, 34, 0.004), hat(-52, 47, 0.0050), hat(0, 58, 0.0050), hat(52, 44, 0.0050), hat(74, 26, 0.0060)]
    hose(p, path, 0.0044, "rubber", 8)
    for q in (path[1], path[3]):
        nn = (q - HAT).normalized()
        clamp(p, q, path[3] - path[1], nn, 0.0044)
    m = frame(hat(90, 14, 0.010), (0, 1, 0), (0, 0.2, 1))
    mbox(p, "dark", m, (0.064, 0.040, 0.026), 0.007, 2)
    mbox(p, "team", sub(m, 0, 0.004, 0.0135), (0.030, 0.0080, 0.0030), 0.001, 1)
    q = hat(90, 47, 0.0004)
    serial(p, plane(q, (q - HAT).normalized(), (1, 0, 0)), "05", 0.032, "dark", 0.0014)
    # O autocolante da roda dentada, do lado esquerdo.
    for d in (196,):
        q = hat(d, 30, 0.0010)
        g = frame(q, (q - HAT).normalized())
        gear(p, "dark", g, 0.0240, 9, 0.0024)
        mtube(p, "trim", sub(g, 0, 0.0010, 0), 0.0080, 0.0024, 14)
    # O lápis atrás da orelha direita.
    a, b = Vector((0.163, 1.7200, -0.150)), Vector((0.170, 1.7140, 0.050))
    d = (b - a).normalized()
    rod(p, "hazard", a, b, 0.0064, 6)
    mtube(p, "label", frame(a - d * 0.008, -d), 0.0062, 0.016, 6, radius2=0.0022)
    mtube(p, "dark", frame(a - d * 0.0185, -d), 0.0022, 0.006, 6, radius2=0.0004)
    mtube(p, "metal", frame(b + d * 0.004, d), 0.0068, 0.010, 10)
    mtube(p, "team", frame(b + d * 0.013, d), 0.0062, 0.010, 10, bevel=0.002)


# ======================================================================================
# Costas: a sentinela dobrada (a segunda minigun) e o tubo das plantas
# ======================================================================================
def backpack(p):
    rack = T(0, 1.268, 0.262)
    for x in (-0.118, 0.118):
        rod(p, "metal", at(rack, x, -0.125, -0.012), at(rack, x, 0.125, 0.002), 0.0070, 10)
    for y in (-0.096, 0.096):
        rod(p, "metal", at(rack, -0.126, y, -0.004), at(rack, 0.126, y, -0.004), 0.0062, 10)
        for x in (-0.118, 0.118):
            mbox(p, "dark", at_m(rack, x, y, -0.026), (0.022, 0.026, 0.050), 0.005, 2)
    # A sentinela: a caixa, o olho, a minigun para cima e as três pernas recolhidas.
    m = T(-0.062, 1.275, 0.304) @ Matrix.Rotation(math.radians(-4), 4, "X")
    mbox(p, "shell", m, (0.118, 0.150, 0.082), 0.018, 3)
    mbox(p, "trim", sub(m, 0, -0.060, 0), (0.124, 0.022, 0.088), 0.008, 2)
    for k in range(5):
        x = -0.046 + 0.023 * k
        bn.prism(p, "dark", sub(m, x, -0.060, 0.0445), [(-0.008, -0.0095), (0.002, -0.0095), (0.009, 0.0095), (-0.001, 0.0095)], 0.0020, 0.0)
    eye = frame(at(m, 0, 0.018, 0.041), (0, 0, 1), (0, 1, 0))
    mtube(p, "metal", eye, 0.0330, 0.014, 28, bevel=0.003)
    mtube(p, "dark", sub(eye, 0, 0.0060, 0), 0.0262, 0.006, 26)
    dome(p, "glow", sub(eye, 0, 0.0080, 0), 0.0165, 0.008, 20)
    up = sub(m, 0, 0.075, -0.004)
    mtube(p, "dark", sub(up, 0, 0.014, 0), 0.0420, 0.030, 26, bevel=0.005)
    nut(p, "metal", sub(up, 0, 0.036, 0), 0.0400, 0.016)
    for k in range(6):
        a = math.radians(60 * k)
        mtube(p, "metal", sub(up, 0.0225 * math.cos(a), 0.125, 0.0225 * math.sin(a)), 0.0082, 0.170, 10)
        mtube(p, "dark", sub(up, 0.0225 * math.cos(a), 0.2105, 0.0225 * math.sin(a)), 0.0054, 0.003, 8)
    for v in (0.105, 0.188):
        mtube(p, "dark", sub(up, 0, v, 0), 0.0350, 0.012, 24, bevel=0.002)
        mring(p, "trim", sub(up, 0, v, 0), 0.0350, 0.0024, 26, 6)
    for k, x in enumerate((-0.040, 0.0, 0.040)):
        a, b = at(m, x, -0.070, 0.030 if k == 1 else 0.014), at(m, x * 1.25, -0.208, 0.026 if k == 1 else 0.004)
        rod(p, "dark", a, a.lerp(b, 0.55), 0.0098, 12)
        thread(p, "metal", frame(a.lerp(b, 0.76), b - a), 0.0074, (b - a).length * 0.42, 0.0085, 10)
        nut(p, "trim", frame(a.lerp(b, 0.56), b - a), 0.0140, 0.011)
        mtube(p, "rubber", frame(b, b - a), 0.0125, 0.012, 14, bevel=0.003)
    # O tubo das plantas, com o papel a espreitar.
    a, b = Vector((0.088, 1.092, 0.292)), Vector((0.140, 1.532, 0.282))
    d = (b - a).normalized()
    rod(p, "rust", a, b, 0.0330, 26)
    for t in (0.0, 1.0):
        mtube(p, "trim", frame(a.lerp(b, t), d), 0.0365, 0.022, 28, bevel=0.004)
    for t in (0.26, 0.74):
        mtube(p, "dark", frame(a.lerp(b, t), d), 0.0350, 0.015, 26, bevel=0.002)
    mtube(p, "label", frame(b + d * 0.030, d), 0.0235, 0.060, 22)
    mring(p, "shell", frame(b + d * 0.0605, d), 0.0160, 0.0026, 18, 6)
    mtube(p, "dark", frame(b + d * 0.0602, d), 0.0100, 0.0016, 14)


def at_m(m, x, y, z):
    return m @ T(x, y, z)


# ======================================================================================
# Ombros e braços de cima
# ======================================================================================
CAP = Body([
    (1.330, 0.268, 0.034, 0.074, 0.084, 0.084), (1.350, 0.269, 0.034, 0.080, 0.092, 0.092), (1.378, 0.266, 0.034, 0.078, 0.090, 0.090),
    (1.406, 0.259, 0.034, 0.066, 0.076, 0.076), (1.426, 0.251, 0.034, 0.046, 0.054, 0.054), (1.436, 0.246, 0.034, 0.018, 0.022, 0.022)], 2.2)


def shoulder(p, side):
    """A ombreira caída, com a faixa de perigo; na direita, o pirilampo; na esquerda, a almotolia."""
    M = ID if side > 0 else S
    solid(p, "dark", M, CAP, 1.336, 1.432, -0.007, nu=30, nv=8)
    for a, b in ((-89.6, 89.6), (90.4, 269.6)):
        shell(p, "shell", M, CAP, (a, b), (1.3580, 1.4345), nu=16, nv=7)
    n = 20
    for k in range(n):
        d0 = -180 + 360 / n * k
        skin(p, "trim" if k % 2 else "dark", M, lambda s, t, d0=d0: CAP.point(d0 + 360 / n * s + 9 * t, lerp(1.3315, 1.3555, t), 0.0036),
             Vector((0.268, 1.343, 0.034)), 0.008, 0.0008, 3, 1)
    top = frame(Vector((side * 0.246, 1.4345, 0.034)), (side * 0.10, 1, 0))
    mtube(p, "metal", top, 0.0260, 0.010, 26, bevel=0.002)
    if side > 0:
        mtube(p, "dark", sub(top, 0, 0.0080, 0), 0.0205, 0.010, 22, bevel=0.002)
        lathe(p, "glow", sub(top, 0, 0.0130, 0), [(0.0175, 0.0), (0.0175, 0.018), (0.0135, 0.028), (0.0060, 0.0325), (0.0, 0.0335)], 24, cap_bottom=True)
        for k in range(3):
            stem(p, "metal", [at(top, 0.0200 * math.cos(a), 0.012, 0.0200 * math.sin(a)) for a in (math.radians(120 * k),)] +
                 [at(top, 0.0195 * math.cos(math.radians(120 * k)), 0.034, 0.0195 * math.sin(math.radians(120 * k))), at(top, 0, 0.0500, 0)], 0.0020, 0.0020, 6)
    else:
        nut(p, "metal", sub(top, 0, 0.0085, 0), 0.0190, 0.0100)
        mtube(p, "team", sub(top, 0, 0.0145, 0), 0.0110, 0.0040, 18, bevel=0.001)
    drum = frame((side * 0.206, SHOULDER.y - 0.004, SHOULDER.z), (1, 0, 0))
    mtube(p, "dark", drum, 0.0400, 0.070, 26, bevel=0.004)
    nut(p, "metal", sub(drum, 0, -side * 0.012, 0), 0.0480, 0.016)


def upper_arm(p, side):
    """A manga arregaçada e, por baixo, o osso à vista: um varão roscado entre porcas, com a mola."""
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mbox(p, "dark", sub(F, 0, -0.020, 0), (0.052, 0.050, 0.060), 0.012, 3)
    sleeve = Body([(-0.150, 0, 0, 0.0505, 0.0520, 0.0520), (-0.120, 0, 0, 0.0530, 0.0550, 0.0560), (-0.070, 0, 0, 0.0540, 0.0570, 0.0580),
                   (-0.028, 0, 0, 0.0500, 0.0530, 0.0530)], 2.2)
    solid(p, "dark", F, sleeve, lift=-0.0070, nu=26, nv=6)
    for a, b in ((-179.5, -0.5), (0.5, 179.5)):
        shell(p, "shell", F, sleeve, (a, b), (-0.1285, -0.0300), nu=16, nv=6)
        shell(p, "trim", F, sleeve, (a, b), (-0.1500, -0.1270), 0.0060, 0.012, 0.0042, 18, 2)
    thread(p, "metal", sub(F, 0, -0.196, 0), 0.0165, 0.100, 0.0135)
    nut(p, "metal", sub(F, 0, -0.158, 0), 0.0320, 0.013)
    nut(p, "trim", sub(F, 0, -ln + 0.050, 0), 0.0300, 0.015)
    for w in (-0.0290, 0.0290):
        rod(p, "metal", at(F, 0, -0.150, w), at(F, 0, -ln + 0.026, w), 0.0056, 10)
    mbox(p, "dark", sub(F, 0, -ln + 0.026, 0), (0.054, 0.036, 0.074), 0.010, 3)


# ======================================================================================
# O antebraço que se transforma
# ======================================================================================
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás). Em repouso, os seis
# canos estão à volta do antebraço, por baixo das três cascas. `arm_motion(t)`: 0 = mão, 1 = minigun.
FORE = Body([
    (-0.222, 0, 0, 0.0740, 0.0740, 0.0740), (-0.200, 0, 0, 0.0800, 0.0800, 0.0800), (-0.150, 0, 0, 0.0850, 0.0850, 0.0850),
    (-0.100, 0, 0, 0.0830, 0.0830, 0.0830), (-0.066, 0, 0, 0.0740, 0.0740, 0.0740), (-0.046, 0, 0, 0.0610, 0.0610, 0.0610)], 2.0)
LN = (ELBOW - WRIST).length
MOUTH_V = -0.232                # a porca do pulso, à boca do antebraço
STORE_R, TIGHT_R = 0.0640, 0.0268       # o eixo dos canos: guardados e apertados
SPREAD = 0.0200                 # quanto a porca se abre para a mão passar
BARREL = (-0.220, -0.074)       # os canos guardados
ADVANCE = 0.1690                # quanto avançam
TELESCOPE = 0.066               # e quanto a boca ainda se estica no fim
TWIST = 120.0                   # e quanto rodam, como um parafuso
RETRACT = 0.158                 # quanto a mão recolhe
SECTOR = 60.0


def wedge_poly(k_in, k_out, n=5):
    """Uma cunha (um sexto de porca) no plano (u, w), com o raio de dentro e o apótema de fora."""
    a = math.radians(SECTOR / 2 - 1.0)
    return [(k_in * math.cos(-a), k_in * math.sin(-a)), (k_out, k_out * math.tan(-a)), (k_out, k_out * math.tan(a)), (k_in * math.cos(a), k_in * math.sin(a))]


def ring_m(F, k, v):
    """Referencial da peça `k` do anel: X para fora do eixo, Y ao longo do antebraço."""
    return F @ T(0, v, 0) @ Matrix.Rotation(math.radians(SECTOR * k + 30), 4, "Y")


def flat_prism(p, role, m, poly, depth, bevel=0.0):
    """Prisma de um polígono (u, w), com a espessura ao longo de v."""
    bn.prism(p, role, m @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), poly, depth, bevel)


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    p = model.part("antebraco" + sfx, bone)
    bn.elbow(p, F @ Matrix.Scale(1.0, 4))
    # A culatra: o disco escuro, o aro e as três calhas por onde as cascas correm.
    mtube(p, "dark", sub(F, 0, -0.052, 0), 0.0520, 0.022, 32, bevel=0.004)
    mtube(p, "metal", sub(F, 0, -0.0660, 0), 0.0480, 0.008, 32, bevel=0.0015)
    nut(p, "trim", sub(F, 0, -0.0350, 0), 0.0420, 0.014)
    mring(p, "metal", sub(F, 0, -0.2210, 0), 0.0735, 0.0036, 36, 8)
    for k in range(3):
        m = F @ Matrix.Rotation(math.radians(120 * k + 30), 4, "Y")
        mbox(p, "dark", sub(m, 0.0550, -0.142, 0), (0.0070, 0.162, 0.0130), 0.002, 1)
        for v in (-0.086, -0.196):
            rod(p, "metal", at(m, 0.0540, v, 0), at(m, 0.0760, v, 0), 0.0042, 8)
    # O tambor dos rebites, junto ao cotovelo, e a calha que os leva à culatra.
    drum = sub(F, 0, -0.022, 0.066, rot=(0, 0, 90))
    mtube(p, "metal", drum, 0.0360, 0.050, 30, bevel=0.004)
    for u in (-0.0270, 0.0270):
        mtube(p, "dark", sub(drum, 0, u, 0), 0.0385, 0.007, 30, bevel=0.0018)
        nut(p, "trim", sub(drum, 0, u * 1.20, 0), 0.0130, 0.006)
    band(p, "metal", [at(F, 0, -0.020, 0.1030), at(F, 0, -0.050, 0.0980), at(F, 0, -0.072, 0.0850)],
         [F.to_3x3() @ Vector((0, 0.2, 1)), F.to_3x3() @ Vector((0, 0, 1)), F.to_3x3() @ Vector((0, -0.4, 1))], 0.034, 0.005)
    for k in range(3):
        p = model.part(f"casca{k}{sfx}", bone)
        c = -90 + 120 * k
        shell(p, "shell", F, FORE, (c - 52, c + 52), (-0.1920, -0.0480), nu=14, nv=9)
        shell(p, "trim", F, FORE, (c - 53, c + 53), (-0.2140, -0.1900), 0.0040, 0.011, 0.0036, 14, 2)
        shell(p, "dark", F, FORE, (c - 48, c + 48), (-0.1880, -0.0560), -0.0078, 0.004, 0.001, 10, 5)
        for d in (-40, 40):
            for v in (-0.070, -0.176):
                q, n = on_body(F, FORE, c + d, v)
                bolt(p, q, n, 0.0050)
        if k == 0:      # à frente: o conta-rebites aceso
            for lo, hi, role, lift, w in ((-0.152, -0.092, "dark", 0.0022, 20), (-0.146, -0.098, "glow", 0.0036, 6)):
                shell(p, role, F, FORE, (c - w, c + w), (lo, hi), lift, 0.005, 0.0016, 6, 3)
            for i in range(4):
                v = -0.104 - 0.012 * i
                for s in (-1, 1):
                    q, n = on_body(F, FORE, c + s * 13, v, 0.0024)
                    mtube(p, "metal", frame(q, n), 0.0030, 0.0030, 8)
        else:
            q, n = on_body(F, FORE, c, -0.122)
            nut(p, "metal", frame(q, n), 0.0200, 0.0070)
            mtube(p, "dark", frame(q + n * 0.004, n), 0.0100, 0.0040, 16)


def barrels(model, side, sfx):
    """Os seis canos com a sua braçadeira, o eixo que os leva e as seis cunhas da porca do pulso."""
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    p = model.part("fuso" + sfx, bone)
    mtube(p, "metal", sub(F, 0, -0.0800, 0), 0.0130, 0.016, 18, bevel=0.002)
    p = model.part("aro" + sfx, bone)
    mring(p, "dark", sub(F, 0, MOUTH_V + 0.0100, 0), 0.0740, 0.0026, 36, 6)
    v0, v1 = BARREL
    p = model.part("boca" + sfx, bone)
    front = sub(F, 0, v0 + 0.0060, 0)
    for k in range(6):
        m = ring_m(F, k, 0)
        mtube(p, "metal", sub(m, TIGHT_R, v0 + 0.044, 0), 0.0088, 0.092, 14)
        mtube(p, "dark", sub(m, TIGHT_R, v0 - 0.0026, 0), 0.0062, 0.0022, 12)
    mtube(p, "dark", front, 0.0415, 0.0110, 6, bevel=0.0018)
    mtube(p, "trim", sub(front, 0, 0.0070, 0), 0.0385, 0.0036, 6, bevel=0.0008)
    nut(p, "metal", sub(front, 0, -0.0058, 0), 0.0130, 0.0060)
    for k in range(6):
        p = model.part(f"cano{k}{sfx}", bone)
        m = ring_m(F, k, 0)
        c = STORE_R
        mtube(p, "metal", sub(m, c, (v0 + v1) / 2, 0), 0.0112, v1 - v0, 14)
        mtube(p, "metal", sub(m, c, v0 + 0.0045, 0), 0.0126, 0.009, 14, bevel=0.0015)
        # A braçadeira: um sexto de anel que se fecha com as outras.
        off = c - TIGHT_R
        flat_prism(p, "dark", sub(m, off, v0 + 0.036, 0), wedge_poly(0.0060, 0.0400), 0.0130, 0.0012)
        flat_prism(p, "trim", sub(m, off, v0 + 0.0445, 0), wedge_poly(0.0180, 0.0410), 0.0040, 0.0008)
        p = model.part(f"cunha{k}{sfx}", bone)
        m = ring_m(F, k, MOUTH_V)
        flat_prism(p, "trim", m, wedge_poly(off - 0.0002, off + 0.0490), 0.0190, 0.0022)
        mtube(p, "dark", sub(m, off + 0.0268, -0.0100, 0), 0.0125, 0.0018, 14)
        q = at(m, off + 0.0430, -0.0100, 0)
        bolt(p, q, F.to_3x3() @ Vector((0, -1, 0)), 0.0044, washer=False)


# ---- a mão: luva de trabalho sem dedos, com as pontas de aço ----
POSES = dict(br.HAND, cabo=((52, 74, 44), (26, 40), 0.55))


def hand_frame(side, pronation=br.PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.42, width * 1.06, 12)
    c = sub(m, 0, -length / 2, 0)
    if last:        # a ponta de aço, com a almofada de borracha
        mbox(p, "metal", c, (height * 0.96, length * 0.94, width * 0.92), 0.0066, 3)
        mbox(p, "rubber", sub(c, -height * 0.34, -length * 0.06, 0), (height * 0.40, length * 0.62, width * 0.72), 0.0036, 2)
    else:
        mbox(p, "rust", c, (height, length * 0.94, width), 0.0056, 3)
        nut(p, "metal", frame(at(c, height * 0.52, 0, 0), c.to_3x3() @ Vector((1, 0, 0))), width * 0.30, 0.0030)


def hand(model, side, sfx, pose="solta"):
    """`pose`: a mão de repouso do modelo (a esquerda segura a chave inglesa)."""
    bone = "mao" + sfx
    rest = br.hand_matrices(hand_frame(side), POSES[pose])
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    thread(p, "metal", sub(H, 0, 0.004, 0), 0.0215, 0.056, 0.0110, 16)
    nut(p, "metal", sub(H, 0, -0.016, 0), 0.0290, 0.009)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "rust", palm, (0.038, 0.076, 0.090), 0.014, 3)
    back = sub(palm, 0.0165, 0.002, 0)
    mbox(p, "rust", back, (0.0150, 0.066, 0.082), 0.0070, 3)
    mbox(p, "trim", sub(palm, 0.0150, -0.0375, 0), (0.0210, 0.0150, 0.0860), 0.0055, 3)
    R = back.to_3x3() @ Vector((1, 0, 0))
    mtube(p, "dark", frame(at(back, 0.0072, 0.004, 0), R), 0.0240, 0.0040, 24, bevel=0.001)
    nut(p, "metal", frame(at(back, 0.0100, 0.004, 0), R), 0.0175, 0.0050)
    mtube(p, "dark", frame(at(back, 0.0128, 0.004, 0), R), 0.0085, 0.0020, 14)
    mbox(p, "dark", sub(palm, 0, 0.0400, 0), (0.0430, 0.0110, 0.0860), 0.0040, 2)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0200, 0.0196, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mtube(p, "metal", sub(base, rot=(90, 0, 0)), 0.0138, 0.0226, 16, bevel=0.0015)
    mbox(p, "rust", sub(base, 0, -0.015, 0), (0.0200, 0.034, 0.0230), 0.007, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0214, 0.0204, k == 1)
    return H


def wrench(p, side=-1):
    """A chave inglesa na mão esquerda: cabo atravessado na palma e a cabeça à frente."""
    H = hand_frame(side)
    # Atravessada na palma, por dentro dos dedos.
    m = sub(H, -0.0300, -0.098, 0, rot=(-90, 0, 0))       # Y ao longo do cabo, para a frente da mão
    if (m.to_3x3() @ Vector((0, 1, 0))).z > 0:
        m = m @ Matrix.Rotation(math.pi, 4, "X")
    mbox(p, "metal", sub(m, 0, -0.030, 0), (0.0125, 0.250, 0.0290), 0.005, 2)
    for s in (-1, 1):
        mbox(p, "trim", sub(m, s * 0.0062, -0.030, 0), (0.0030, 0.150, 0.0165), 0.004, 1)
    mring(p, "metal", sub(m, 0, -0.160, 0, rot=(0, 0, 90)), 0.0140, 0.0062, 20, 8)
    head = sub(m, 0, 0.122, 0.0, rot=(-18, 0, 0))
    poly = [(-0.022, -0.030), (0.022, -0.030), (0.040, 0.004), (0.043, 0.040), (0.026, 0.050), (0.017, 0.022), (-0.004, 0.012), (-0.010, 0.016), (-0.034, 0.012)]
    lie = head @ Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
    bn.prism(p, "metal", lie, poly, 0.0200, 0.0028)
    jaw = [(-0.034, 0.017), (-0.010, 0.021), (-0.012, 0.044), (-0.027, 0.052), (-0.037, 0.040)]
    bn.prism(p, "metal", lie, jaw, 0.0180, 0.0024)
    thread(p, "trim", frame(at(lie, -0.018, -0.004, 0), lie.to_3x3() @ Vector((1, 0, 0))), 0.0098, 0.022, 0.0062, 12)


# ---- o movimento ----
def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist = ease(t, 0.00, 0.12)
    wide = ease(t, 0.09, 0.24)
    pull = ease(t, 0.22, 0.42)
    screw = ease(t, 0.40, 0.68)
    tight = ease(t, 0.68, 0.82)
    away = wide - ease(t, 0.80, 0.94)
    out = {}
    for k in range(3):
        a = math.radians(-90 + 120 * k)
        d = Vector((math.cos(a), 0, math.sin(a)))
        axis = Vector((0, -1, 0)).cross(d)
        hinge = Vector((0, -0.060, 0)) + d * 0.070
        out[f"casca{k}"] = F @ T(*(d * 0.030 * away)) @ T(*hinge) @ Matrix.Rotation(math.radians(9.0 * away), 4, axis) @ T(*(-hinge)) @ Fi
    turn = Matrix.Rotation(math.radians(TWIST * screw), 4, "Y")
    kick = T(0, 0.020 * fire, 0)
    out["aro"] = F @ turn @ Fi
    out["fuso"] = F @ kick @ T(0, -(ADVANCE - 0.012) * screw, 0) @ turn @ Fi
    out["boca"] = F @ kick @ T(0, -(ADVANCE - 0.004) * screw - TELESCOPE * ease(t, 0.83, 0.97, 0.06), 0) @ turn @ Fi
    for k in range(6):
        a = math.radians(SECTOR * k + 30)
        d = Vector((math.cos(a), 0, -math.sin(a)))
        radial = T(*(d * (SPREAD * wide - (STORE_R - TIGHT_R + SPREAD) * tight)))
        out[f"cano{k}"] = F @ kick @ T(0, -ADVANCE * screw, 0) @ turn @ radial @ Fi
        out[f"cunha{k}"] = F @ kick @ turn @ radial @ Fi
    H = F @ T(0, RETRACT * pull, 0) @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(br.PRONATION * (1 - fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now = br.hand_matrices(H, br.mix_pose(pose, "punho", fist))
    rest = br.hand_matrices(hand_frame(side), POSES["solta"])
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas e botas
# ======================================================================================
THIGH = Body([
    (-0.345, 0, 0, 0.0560, 0.0580, 0.0580), (-0.320, 0, 0, 0.0620, 0.0650, 0.0650), (-0.250, 0, 0, 0.0660, 0.0690, 0.0700),
    (-0.180, 0, 0, 0.0690, 0.0720, 0.0740), (-0.128, 0, 0, 0.0660, 0.0690, 0.0710), (-0.104, 0, 0, 0.0590, 0.0610, 0.0620)], 2.3)
SHIN = Body([
    (-0.262, 0, 0, 0.0600, 0.0600, 0.0640), (-0.230, 0, 0, 0.0610, 0.0610, 0.0670), (-0.160, 0, 0, 0.0610, 0.0610, 0.0710),
    (-0.100, 0, 0, 0.0590, 0.0580, 0.0670), (-0.062, 0, 0, 0.0540, 0.0530, 0.0580)], 2.3)


def thigh(p, side):
    """A coxa pendurada no parafuso da anca: o olhal, a mola no varão roscado e a perna larga do
    fato-macaco, com a faixa refletora e o bolso do metro articulado."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    eye = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", eye, 0.0420, 0.074, 28, bevel=0.005)
    for u in (-0.0400, 0.0400):
        mtube(p, "metal", sub(eye, 0, u, 0), 0.0350, 0.008, 26, bevel=0.002)
    thread(p, "metal", sub(F, 0, -0.078, 0), 0.0170, 0.090, 0.0130)
    mtube(p, "dark", sub(F, 0, -0.042, 0), 0.0350, 0.014, 24, bevel=0.003)
    spring(p, "metal", sub(F, 0, -0.076, 0), 0.0300, 0.0052, 0.056, 3.5)
    mtube(p, "trim", sub(F, 0, -0.106, 0), 0.0480, 0.012, 28, bevel=0.003)
    solid(p, "dark", F, THIGH, lift=-0.0080, nu=30, nv=8)
    for lo, hi in ((-0.2150, -0.1100), (-0.3400, -0.2370)):
        for a, b in ((-89.4, 89.4), (90.6, 269.4)):
            shell(p, "shell", F, THIGH, (a, b), (lo, hi), nu=16, nv=6)
    for a, b in ((-89.7, 89.7), (90.3, 269.7)):
        shell(p, "trim", F, THIGH, (a, b), (-0.2350, -0.2170), 0.0032, 0.010, 0.0030, 18, 2)
    # O bolso de fora e o metro articulado amarelo.
    q, n = on_body(F, THIGH, 4, -0.168, 0.002)
    m = frame(q, F.to_3x3() @ Vector((0, 1, 0)), n)
    mbox(p, "shell", sub(m, 0, -0.006, 0.006), (0.066, 0.066, 0.018), 0.008, 3)
    mbox(p, "shell", sub(m, 0, 0.022, 0.0105), (0.070, 0.020, 0.018), 0.006, 2)
    for x in (-0.010, -0.0015, 0.007):
        mbox(p, "hazard" if x < 0.005 else "label", sub(m, x, 0.052, 0.004), (0.0070, 0.052, 0.0110), 0.002, 1)
    mtube(p, "metal", frame(at(m, 0, 0.022, 0.0205), n), 0.0060, 0.004, 12)
    for v in (-0.128, -0.328):
        for d in (-60, -120):
            q, n = on_body(F, THIGH, d, v)
            bolt(p, q, n, 0.0050)
    # O garfo do joelho.
    mbox(p, "dark", sub(F, 0, -0.350, 0), (0.092, 0.024, 0.078), 0.010, 3)
    for x in (-0.0520, 0.0520):
        mbox(p, "dark", sub(F, x, -ln + 0.020, 0.002), (0.0130, 0.076, 0.058), 0.0050, 3)


def knee(p, F):
    """O joelho: eixo com porca de orelhas por fora e a joelheira de obra, presa com correia."""
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0380, 0.094, 28, bevel=0.004)
    mtube(p, "metal", ax, 0.0170, 0.150, 16)
    wing(p, sub(F, 0.0600, 0, 0, rot=(0, 0, -90)) @ Matrix.Rotation(math.radians(35), 4, "Y"), 0.92)
    nut(p, "metal", sub(F, -0.0650, 0, 0, rot=(0, 0, 90)), 0.0240, 0.014)

    def pad(x, y):
        return Vector((0.0580 * math.sin(math.radians(78 * x)) / math.sin(math.radians(78)), 0.072 * y - 0.004,
                       -0.034 - 0.044 * math.cos(math.radians(78 * x)) * (1 - 0.42 * abs(y) ** 2.4)))
    oval(p, "trim", F, pad, Vector((0, 0, 0)), round_edge(3.0), 0.013, 0.0045, 40, 6)
    mbox(p, "dark", sub(F, 0, -0.004, -0.032), (0.088, 0.104, 0.044), 0.018, 3)
    q = (F @ Vector((*pad(0, 0.05), 1))).to_3d()
    n = F.to_3x3() @ Vector((0, 0, -1))
    nut(p, "dark", frame(q - n * 0.0010, n), 0.0270, 0.0080)
    nut(p, "metal", frame(q + n * 0.0030, n), 0.0190, 0.0070)
    for y in (-0.040, 0.034):
        pts = [at(F, 0.0600 * math.cos(math.radians(a)), y, 0.0520 * math.sin(math.radians(a)) - 0.004) for a in range(-20, 201, 20)]
        band(p, "rust", pts, [q_ - at(F, 0, y, 0) for q_ in pts], 0.017, 0.004)


def shin(p, side):
    """A canela: a perna do fato-macaco com a bainha virada e, em baixo, o tornozelo à vista: o tubo,
    as porcas e, atrás, um esticador de rosca a fazer de tendão."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0080, nu=30, nv=8)
    for a, b in ((-89.4, 89.4), (90.6, 269.4)):
        shell(p, "shell", F, SHIN, (a, b), (-0.2330, -0.0680), nu=16, nv=9)
        shell(p, "trim", F, SHIN, (a, b), (-0.2620, -0.2300), 0.0070, 0.014, 0.0050, 18, 3)
    for d, v in ((-60, -0.092), (-120, -0.092), (-60, -0.215), (-120, -0.215)):
        q, n = on_body(F, SHIN, d, v)
        bolt(p, q, n, 0.0050)
    # Um remendo cosido, que as calças já são velhas.
    patch_ = lambda x, y: SHIN.point(-62 + 17 * x, -0.150 + 0.030 * y, 0.0024)
    oval(p, "rust", F, patch_, Vector((0, -0.150, 0)), round_edge(5), 0.004, 0.0010, 28, 3)
    for k in range(4):
        x = lerp(-0.7, 0.7, k / 3)
        for y in (-0.92, 0.92):
            a, b = patch_(x, y * 0.86), patch_(x, y * 1.14)
            rod(p, "label", (F @ Vector((*a, 1))).to_3d(), (F @ Vector((*b, 1))).to_3d(), 0.0014, 6)
    mtube(p, "metal", sub(F, 0, -0.305, 0), 0.0270, 0.100, 24, bevel=0.002)
    nut(p, "dark", sub(F, 0, -0.284, 0), 0.0420, 0.016)
    nut(p, "metal", sub(F, 0, -0.334, 0), 0.0370, 0.014)
    # O esticador.
    a, b = at(F, 0, -0.262, 0.052), at(F, 0, -ln + 0.020, 0.058)
    thread(p, "metal", frame((a + b) / 2, b - a), 0.0085, (b - a).length, 0.0090, 10)
    nut(p, "trim", frame((a + b) / 2, b - a), 0.0165, 0.036)
    for q in (a, b):
        ball(p, "dark", q, 0.0125, 12)


# A bota de biqueira de aço (w, meia largura, altura do peito acima da sola).
BOOT = ((-0.2380, 0.0015, 0.0012), (-0.2365, 0.022, 0.016), (-0.229, 0.044, 0.034), (-0.212, 0.064, 0.050), (-0.182, 0.0760, 0.058), (-0.146, 0.0790, 0.061),
        (-0.108, 0.0760, 0.068), (-0.070, 0.0700, 0.080), (-0.036, 0.0660, 0.090), (-0.020, 0.0650, 0.094), (0.030, 0.0640, 0.098),
        (0.062, 0.0640, 0.092), (0.086, 0.0580, 0.074), (0.102, 0.0470, 0.050), (0.111, 0.0300, 0.026), (0.1150, 0.0130, 0.011), (0.1170, 0.0015, 0.0012))
G = -ANKLE.y
SOLE_V = G + 0.040
TOE_HINGE = (-0.076, -0.108)


@contextmanager
def boots():
    """As botas usam a construção das do BROTO (broto_novo.boot, sole, boot_part) com esta forma."""
    names = ("BOOT", "G", "SOLE_V", "TOE_HINGE")
    saved = {n: getattr(br, n) for n in names}
    for n in names:
        setattr(br, n, globals()[n])
    try:
        yield
    finally:
        for n, v in saved.items():
            setattr(br, n, v)


def lugs(p, F, w0, w1):
    """Os rastos da sola, dos dois lados."""
    n = max(2, int((w1 - w0) / 0.026))
    for k in range(n):
        w = lerp(w0, w1, (k + 0.5) / n)
        u = br.boot(0, w).x
        for s in (-1, 1):
            mbox(p, "rubber", sub(F, s * (u + 0.004), G + 0.012, w), (0.014, 0.022, 0.0150), 0.003, 1)


def foot(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        br.sole(p, F, hw + 0.002, 0.022, G, G + 0.028, grow=0.007)
        br.sole(p, F, 0.0225, 0.117, G, G + 0.032, grow=0.007)
        br.sole(p, F, hw + 0.002, 0.117, G + 0.0325, G + 0.0405, "label", 0.0036, 0.002)
        lugs(p, F, hw + 0.012, 0.100)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.010) for w in (hw + 0.012, -0.034, 0.0, 0.034, 0.084) for d in (2, 40, 90, 140, 178)])
        br.boot_part(p, "rust", F, hw + 0.0025, -0.0260, nv=8)
        br.boot_part(p, "rust", F, 0.0230, 0.1168, nv=14)
        br.boot_part(p, "trim", F, 0.0600, 0.0980, 0.0034, 0.008, 0.0028, (58, 122), 8, 5)
        # A pala e os atacadores: cordões de lado a lado, com ilhós de aço.
        flap = lambda s, t: br.boot(lerp(66, 114, s), lerp(hw + 0.006, -0.028, t), 0.0040)
        skin(p, "dark", F, flap, Vector((0, SOLE_V, -0.06)), 0.006, 0.0020, 8, 8)
        for k in range(4):
            w = lerp(hw + 0.012, -0.034, k / 3)
            a, b = br.boot(57, w, 0.0030), br.boot(123, w - 0.004 * (-1) ** k, 0.0030)
            mid = br.boot(90, w, 0.0110)
            hose(p, [(F @ Vector((*q, 1))).to_3d() for q in (a, mid, b)], 0.0030, "label", 6)
            for q, d in ((a, 57), (b, 123)):
                n = (br.boot(d, w, 0.012) - br.boot(d, w)).normalized()
                mtube(p, "metal", frame((F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ n), 0.0058, 0.0040, 12)
        # O tornozelo: a caixa, o eixo e uma porca de cada lado.
        mbox(p, "dark", sub(F, 0, -0.024, 0.002), (0.090, 0.070, 0.044), 0.011, 3)
        ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
        mtube(p, "metal", ax, 0.0160, 0.136, 16)
        for u in (-0.0540, 0.0540):
            mtube(p, "dark", sub(ax, 0, u, 0), 0.0320, 0.010, 26, bevel=0.002)
            nut(p, "trim", sub(ax, 0, u * 1.18, 0), 0.0250, 0.011)
        return F


def toe(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        br.sole(p, F, -0.2380, hw - 0.002, G, G + 0.028, grow=0.007)
        br.sole(p, F, -0.2380, hw - 0.002, G + 0.0325, G + 0.0405, "label", 0.0036, 0.002)
        lugs(p, F, -0.205, hw - 0.006)
        arc = lambda d: -0.166 - 0.022 * (1 - math.sin(math.radians(d))) ** 1.2
        cap = lambda s_, t: br.boot(lerp(1, 179, s_), lerp(-0.2378, arc(lerp(1, 179, s_)), t), 0.0034)
        skin(p, "metal", F, cap, Vector((0, SOLE_V, -0.19)), 0.010, 0.0034, 26, 12)
        rear = lambda s_, t: br.boot(lerp(1, 179, s_), lerp(arc(lerp(1, 179, s_)) + 0.0010, hw - 0.0020, t))
        skin(p, "rust", F, rear, Vector((0, SOLE_V, -0.14)), 0.010, 0.0030, 24, 7)
        for d in (24, 57, 90, 123, 156):
            w = arc(d) - 0.0100
            q = br.boot(d, w, 0.0034)
            n = (br.boot(d, w, 0.014) - q).normalized()
            bolt(p, (F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ n, 0.0048, washer=False)
        mtube(p, "metal", sub(F, 0, hv + 0.004, hw, rot=(0, 0, 90)), 0.0074, 0.164, 14)
        for s in (-1, 1):
            nut(p, "trim", sub(F, s * 0.0820, hv + 0.004, hw, rot=(0, 0, 90)), 0.0120, 0.008)


# ======================================================================================
# A ultimate: a sentinela de minigun que ele monta no chão
# ======================================================================================
# Virada para +Z, como o jogo a aponta, com a origem no chão. O cubo fica parado; o jogo põe três
# pernas (modeladas na charneira, a sair para +Z), roda o corpo para o alvo e faz a minigun recuar e
# rodar. O eixo dos canos fica a 0,60 m, como na sentinela de sempre.
SENTRY_HINGE = Vector((0, 0.300, 0.150))
SENTRY_AXIS = Vector((0, 0.600, 0.060))


def sentry_base(p):
    nut(p, "trim", T(0, 0.300, 0), 0.170, 0.062)
    for y in (0.262, 0.338):
        mtube(p, "dark", T(0, y, 0), 0.150, 0.016, 34, bevel=0.003)
    gear(p, "metal", T(0, 0.360, 0), 0.200, 20, 0.026)
    # O aro das luzes de vida, e por baixo o fuso com a sapata.
    mring(p, "dark", T(0, 0.330, 0), 0.265, 0.016, 40, 8)
    for k in range(6):
        a = math.radians(60 * k)
        rod(p, "dark", (0.150 * math.cos(a), 0.332, 0.150 * math.sin(a)), (0.262 * math.cos(a), 0.331, 0.262 * math.sin(a)), 0.0090, 8)
    thread(p, "metal", T(0, 0.160, 0), 0.0400, 0.200, 0.0260, 18)
    nut(p, "dark", T(0, 0.210, 0), 0.0700, 0.030)
    mtube(p, "dark", T(0, 0.048, 0), 0.0560, 0.030, 24, radius2=0.0460, bevel=0.005)
    mtube(p, "rubber", T(0, 0.018, 0), 0.0780, 0.034, 26, radius2=0.0620, bevel=0.006)


def sentry_leg(p):
    """Uma perna de aranha, no espaço da charneira: o eixo com porcas, o braço de chapa, o joelho e a
    canela azul com um varão roscado até à sapata."""
    knee_, foot_ = Vector((0, 0.100, 0.215)), Vector((0, -0.262, 0.335))
    ax = frame((0, 0, 0), (1, 0, 0))
    mtube(p, "metal", ax, 0.0330, 0.100, 20, bevel=0.004)
    for s_ in (-1, 1):
        nut(p, "trim", sub(ax, 0, s_ * 0.058, 0), 0.0300, 0.018)
        m = frame(knee_ * 0.5 + Vector((s_ * 0.030, 0, 0)), knee_, (1, 0, 0))
        mbox(p, "dark", m, (0.056, knee_.length + 0.050, 0.014), 0.005, 2)
        mbox(p, "trim", sub(m, 0, 0, s_ * 0.0080), (0.026, knee_.length * 0.62, 0.0040), 0.0015, 1)
    ax = frame(knee_, (1, 0, 0))
    mtube(p, "metal", ax, 0.0300, 0.088, 20, bevel=0.003)
    for s_ in (-1, 1):
        nut(p, "metal", sub(ax, 0, s_ * 0.050, 0), 0.0240, 0.014)
    d = foot_ - knee_
    rod(p, "shell", knee_ + d * 0.04, knee_ + d * 0.52, 0.0340, 20)
    mtube(p, "trim", frame(knee_ + d * 0.30, d), 0.0365, 0.026, 22, bevel=0.003)
    thread(p, "metal", frame(knee_ + d * 0.74, d), 0.0200, d.length * 0.46, 0.0190, 14)
    nut(p, "trim", frame(knee_ + d * 0.55, d), 0.0420, 0.028)
    nut(p, "metal", frame(knee_ + d * 0.86, d), 0.0310, 0.020)
    ball(p, "dark", foot_ + Vector((0, 0.010, 0)), 0.0300, 14)
    mtube(p, "dark", T(foot_.x, foot_.y - 0.006, foot_.z), 0.0600, 0.022, 24, radius2=0.0480, bevel=0.004)
    mtube(p, "rubber", T(foot_.x, foot_.y - 0.027, foot_.z), 0.0700, 0.022, 26, radius2=0.0640, bevel=0.005)


def sentry_body(p):
    """O corpo, que roda na cremalheira: a caixa azul com a faixa de perigo e a da equipa, a cabecinha
    com o olho e um capacete igual ao do mestre, e o tambor dos rebites com a calha."""
    mtube(p, "dark", T(0, 0.395, 0), 0.1150, 0.050, 32, bevel=0.005)
    mtube(p, "metal", T(0, 0.425, 0), 0.1000, 0.018, 30, bevel=0.003)
    mbox(p, "shell", T(0, 0.585, -0.030), (0.290, 0.310, 0.290), 0.044, 3)
    mbox(p, "trim", T(0, 0.468, -0.030), (0.306, 0.052, 0.306), 0.020, 2)
    mbox(p, "team", T(0, 0.690, -0.030), (0.300, 0.026, 0.300), 0.010, 2)
    for turn in range(4):
        side = T(0, 0.468, -0.030) @ Matrix.Rotation(math.radians(90 * turn), 4, "Y")
        for k in range(5):
            bn.prism(p, "dark", sub(side, -0.106 + 0.053 * k, 0, 0.1535), [(-0.021, -0.0225), (0.004, -0.0225), (0.021, 0.0225), (-0.004, 0.0225)], 0.0030, 0.0)
        for x in (-0.104, 0.104):
            bolt(p, at(side, x, 0.165, 0.1445), side.to_3x3() @ Vector((0, 0, 1)), 0.0085)
    # A boca do canhão: o aro com seis parafusos.
    port = frame((0, SENTRY_AXIS.y, 0.120), (0, 0, 1), (0, 1, 0))
    mtube(p, "dark", port, 0.1080, 0.050, 34, bevel=0.005)
    mring(p, "metal", sub(port, 0, 0.024, 0), 0.0960, 0.0100, 36, 8)
    for k in range(6):
        a = math.radians(60 * k + 30)
        nut(p, "trim", sub(port, 0.0960 * math.cos(a), 0.033, 0.0960 * math.sin(a)), 0.0110, 0.009)
    # A cabecinha: o olho, as sobrancelhas e o capacete.
    mbox(p, "shell", T(0, 0.782, -0.020), (0.176, 0.110, 0.170), 0.034, 3)
    eye = frame((0, 0.784, 0.064), (0, 0, 1), (0, 1, 0))
    mtube(p, "metal", eye, 0.0480, 0.026, 30, bevel=0.004)
    mtube(p, "dark", sub(eye, 0, 0.0100, 0), 0.0400, 0.012, 28)
    dome(p, "glow", sub(eye, 0, 0.0150, 0), 0.0320, 0.014, 24)
    for s_ in (-1, 1):
        leaf(p, "label", (s_ * 0.008, 0.822, 0.094), (s_ * 0.92, 0.34, -0.10), (0, 0.15, 1.0), 0.066, 0.034, curl=24, fold=0.20, thick=0.0120, vein=None,
             widest=0.42, sharp=0.70)
        mtube(p, "trim", frame((s_ * 0.094, 0.784, -0.020), (s_, 0, 0)), 0.0330, 0.022, 24, bevel=0.005)
    lathe(p, "trim", T(0, 0.838, -0.014), [(0.128, -0.008), (0.130, -0.002), (0.108, 0.006), (0.104, 0.030), (0.088, 0.060), (0.056, 0.082), (0.020, 0.090), (0.0, 0.091)], 36,
          cap_bottom=True)
    for x in (-0.042, 0.0, 0.042):
        k = math.sqrt(1 - (x / 0.112) ** 2)
        stem(p, "trim", [(x, 0.846 + 0.090 * k * math.cos(math.radians(a)), -0.014 + 0.106 * k * math.sin(math.radians(a))) for a in (-66, -33, 0, 33, 66)], 0.0095, 0.0095, 8)
    # O tambor dos rebites, de lado, com a calha até à boca.
    drum = frame((0.196, 0.590, -0.050), (1, 0, 0), (0, 0, 1))
    mtube(p, "metal", drum, 0.0920, 0.086, 34, bevel=0.006)
    for x in (-0.040, 0.040):
        mtube(p, "dark", sub(drum, 0, x, 0), 0.0980, 0.013, 34, bevel=0.003)
    nut(p, "trim", sub(drum, 0, 0.052, 0), 0.0320, 0.016)
    for k in range(6):
        a = math.radians(60 * k)
        mtube(p, "glow", sub(drum, 0.0620 * math.cos(a), 0.0475, 0.0620 * math.sin(a)), 0.0085, 0.004, 12)
    band(p, "metal", [(0.196, 0.655, 0.018), (0.190, 0.650, 0.070), (0.150, 0.632, 0.122), (0.104, 0.612, 0.136)],
         [(0.2, 0.5, 1), (0.6, 0.2, 1), (0.6, 0.1, 1), (0.2, 0.1, 1)], 0.050, 0.010)
    # Do outro lado, a manivela e o «05»; atrás, a grelha.
    crank = frame((-0.150, 0.590, -0.050), (-1, 0, 0), (0, 1, 0))
    mtube(p, "metal", crank, 0.0300, 0.022, 22, bevel=0.003)
    rod(p, "metal", at(crank, 0, 0.016, 0), at(crank, 0.050, 0.016, 0.050), 0.0095, 10)
    rod(p, "rust", at(crank, 0.050, 0.010, 0.050), at(crank, 0.050, 0.066, 0.050), 0.0140, 14)
    serial(p, plane((-0.1455, 0.640, 0.052), (-1, 0, 0), (0, 0, 1)), "05", 0.040, "trim", 0.0030)
    for k in range(4):
        mbox(p, "dark", T(0, 0.540 + 0.034 * k, -0.1755), (0.150, 0.014, 0.010), 0.004, 1)


def sentry_gun(p):
    """A minigun, no eixo dos canos (a sair para +Z)."""
    up = frame((0, 0, 0), (0, 0, 1), (0, 1, 0))         # Y ao longo dos canos
    thread(p, "metal", sub(up, 0, 0.230, 0), 0.0270, 0.420, 0.0230, 16)
    nut(p, "trim", sub(up, 0, 0.098, 0), 0.0820, 0.040)
    for k in range(6):
        a = math.radians(60 * k)
        u, w = 0.0530 * math.cos(a), 0.0530 * math.sin(a)
        mtube(p, "metal", sub(up, u, 0.360, w), 0.0205, 0.560, 16)
        mtube(p, "metal", sub(up, u, 0.628, w), 0.0235, 0.030, 16, bevel=0.003)
        mtube(p, "dark", sub(up, u, 0.6425, w), 0.0135, 0.004, 14)
    for v, role in ((0.270, "team"), (0.545, "trim")):
        mtube(p, "dark", sub(up, 0, v, 0), 0.0900, 0.036, 6, bevel=0.005)
        mtube(p, role, sub(up, 0, v, 0), 0.0930, 0.012, 6, bevel=0.002)
    nut(p, "metal", sub(up, 0, 0.565, 0), 0.0260, 0.024)


def sentry_scene():
    """A sentinela montada, para os renders."""
    model = bn.Model()
    sentry_base(model.part("base", None))
    q = model.part("pernas", None)

    class At:
        def __init__(self, m):
            self.m = m

        def add(self, role, bm, matrix):
            q.add(role, bm, self.m @ matrix)
    for k in range(3):
        sentry_leg(At(Matrix.Rotation(math.radians(180 + 120 * k), 4, "Y") @ T(*SENTRY_HINGE)))
    sentry_body(model.part("corpo", None))
    g = model.part("minigun", None)
    sentry_gun(type("Gun", (), {"add": lambda _s, role, bm, m: g.add(role, bm, T(*SENTRY_AXIS) @ m)})())
    return model


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    p = model.part("peito", "peito")
    torso(p)
    backpack(model.part("mochila", "peito"))
    waist(model.part("cintura", "cintura"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        barrels(model, side, sfx)
        hand(model, side, sfx, "solta" if side > 0 else "cabo")
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)
    wrench(model.part("chave", "mao.L"))


def bones():
    out = [
        ("bacia", None, Vector((0, 0.900, 0.008)), Vector((0, 0.985, 0.012))),
        ("cintura", "bacia", Vector((0, 0.985, 0.012)), Vector((0, 1.040, 0.012))),
        ("peito", "cintura", Vector((0, 1.040, 0.012)), NECK[0]),
        ("pescoco", "peito", NECK[0], NECK[1]),
        ("cabeca", "pescoco", NECK[1], Vector((0, 1.870, -0.068))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.15),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, -0.086, -0.22))]
    return out


def build_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = bn.Model()
    build_body(model)
    mats = bn.materials("estudio", "calmo", PALETTE)
    for role, rough, metal in (("metal", 0.34, 0.85), ("shell", 0.46, 0.0), ("trim", 0.40, 0.0), ("rust", 0.62, 0.0), ("label", 0.55, 0.0)):
        bsdf = mats[role].node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value = rough, metal
    mats["face"] = mats["screen"]
    arm = bn.make_rig(bones())
    arm.name = arm.data.name = "ROSCA_esqueleto"
    return bn.make_objects(model, mats, arm), arm, mats


SHOTS = {"frente": (0.0, 0.04, -1.0), "tres_quartos": (-0.62, 0.10, -0.78), "lado": (-1.0, 0.03, 0.0), "costas": (0.45, 0.14, 0.88)}
ARM_PIECES = ("antebraco", "casca", "fuso", "aro", "boca", "cano", "cunha", "palma", "dedo", "polegar")


def is_arm(name):
    return name.endswith(".R") and name.startswith(ARM_PIECES) and not name.startswith("dedos")


def estudio(outdir, names=()):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    build_scene()
    cam = br.stage(900, 1200)
    for name, d in SHOTS.items():
        if not names or name in names:
            bn.aim(cam, (0, 0.945, 0.02), d, dist=6.9)
            bn.shot(out / f"estudio-{name}.png")


def braco(outdir, times=()):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene()
    cam = br.stage(520, 760, 64, floor=False)
    F = limb(ELBOW, WRIST, 1)
    bn.show(objs, is_arm)
    bn.aim(cam, at(F, 0, -0.215, 0), F.to_3x3() @ Vector((0.62, 0.10, -0.78)), dist=2.45, up=F.to_3x3() @ Vector((0, 1, 0)))
    for t in [float(x) for x in times] or [0.0, 0.18, 0.30, 0.42, 0.54, 0.68, 0.82, 1.0]:
        br.apply_motion(objs, arm_motion(t), ".R")
        bn.shot(out / f"braco-{int(round(t * 100)):03d}.png")


CLOSE_UPS = (
    ("cara", (0.0, 1.660, -0.10), (-0.30, 0.04, -0.95), 2.30), ("perfil", (0.0, 1.560, -0.02), (-1.0, 0.05, -0.12), 2.80),
    ("peito", (0.0, 1.230, 0.0), (-0.42, 0.12, -0.90), 2.60), ("ancas", (0.0, 0.920, 0.0), (-0.40, 0.12, -0.90), 2.00),
    ("cinto", (0.05, 0.930, 0.0), (0.80, 0.16, 0.58), 2.00), ("costas", (0.0, 1.290, 0.16), (0.40, 0.18, 0.90), 2.90),
    ("mao", (-0.350, 0.800, -0.03), (-0.75, 0.10, -0.66), 1.90), ("joelho", (-0.124, 0.480, 0.0), (-0.72, 0.12, -0.70), 1.80),
    ("bota", (-0.150, 0.130, -0.04), (-0.66, 0.34, -0.72), 1.60),
)


def perto(outdir, names=()):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    build_scene()
    cam = br.stage(700, 700, 40, floor=False)
    for name, target, d, dist in CLOSE_UPS:
        if not names or name in names:
            bn.aim(cam, target, d, dist=dist)
            bn.shot(out / f"perto-{name}.png")


def escala(outdir):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    build_scene()
    move = lambda obs, x: [setattr(o, "location", o.location + Vector((x, 0, 0))) for o in obs]
    for module, x in ((br, 1.10), (bn, -1.10)):
        model = bn.Model()
        module.build_body(model)
        mats = bn.materials("estudio", "calmo", module.PALETTE)
        if module is br:
            br.set_mood(mats, "calmo")
        objs = bn.make_objects(model, mats)
        if module is bn:
            bn.set_state(objs)
        move(objs, x)
    cam = br.stage(1500, 1000)
    bn.aim(cam, (0.02, 1.02, 0), (-0.16, 0.07, -0.98), dist=9.6)
    bn.shot(out / "escala.png")


def sentinela(outdir):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = bn.materials("estudio", "calmo", PALETTE)
    bn.make_objects(sentry_scene(), mats)
    cam = br.stage(800, 800, 48)
    for name, d in (("frente", (0.62, 0.34, 0.80)), ("costas", (-0.60, 0.40, -0.80))):
        bn.aim(cam, (0, 0.450, 0.06), d, dist=3.3)
        bn.shot(out / f"sentinela-{name}.png")


def main():
    args = sys.argv[1:]
    cmd = args[0] if args else ""
    if cmd in ("estudio", "braco", "perto"):
        {"estudio": estudio, "braco": braco, "perto": perto}[cmd](args[1], args[2:])
    elif cmd in ("escala", "sentinela"):
        {"escala": escala, "sentinela": sentinela}[cmd](args[1])
    elif cmd == "blend":
        build_scene()
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[1]).resolve()), compress=True)
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
