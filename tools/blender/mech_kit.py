"""Kit mecânico dos robôs v2: articulações, painéis, mãos e pés construídos como máquinas.

Importado por robot_kit.py, que lhe passa a classe Part e o registo de peças. As regras de
construção (ver docs/ROBOS-V2.md):
- três camadas: blindagem pintada (shell/trim) sobre um chassis escuro (dark), com as
  juntas em metal (metal) e vedantes e cabos em borracha (rubber);
- nenhuma blindagem cola a outra: há sempre uma fenda escura entre painéis e uma folga
  maior à volta de cada articulação, onde se vê o eixo;
- cada articulação diz como roda: rolamento com parafusos, garfo, eixo e tampas;
- os parafusos seguram duas peças (anéis à volta das juntas, cantos das tampas), nunca soltos.

Coordenadas em unidades do Godot: Y para cima, frente em -Z, direita em +X.
"""
import math

import bmesh
from mathutils import Matrix, Vector

Part = None
part = None
HEADS = None


def setup(part_class, register, heads):
    global Part, part, HEADS
    Part, part, HEADS = part_class, register, heads
    define_parts()


# ======================================================================================
# Referenciais: cada peça orientada vive num referencial local (u, v, w) = (lado, eixo, frente)
# ======================================================================================
def frame(origin, axis, front=(0, 0, -1)):
    """Matriz com o Y local ao longo de `axis` e o Z local o mais perto possível de `front`."""
    y = Vector(axis).normalized()
    f = Vector(front)
    z = f - y * f.dot(y)
    if z.length < 1e-4:
        z = Vector((1, 0, 0)) - y * y.x
    z.normalize()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(origin)
    return m


def axis_frame(origin, axis):
    """Referencial para cilindros: Y local ao longo de `axis` ('x', 'y', 'z' ou vetor)."""
    named = {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1), "-x": (-1, 0, 0), "-z": (0, 0, -1), "-y": (0, -1, 0)}
    a = named.get(axis, axis) if isinstance(axis, str) else axis
    front = (0, 0, -1) if abs(Vector(a).z) < 0.9 else (0, 1, 0)
    return frame(origin, a, front)


def plane(origin, normal, right):
    """Referencial de uma marcação: Y local = normal da superfície, X local = a direita de quem
    olha para ela, Z local = para cima no texto. É um referencial esquerdo; Part.add vira as
    faces quando o determinante é negativo."""
    y = Vector(normal).normalized()
    x = Vector(right) - y * Vector(right).dot(y)
    x.normalize()
    z = y.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(origin)
    return m


def at(m, u=0.0, v=0.0, w=0.0):
    """Ponto (u, v, w) de um referencial, em coordenadas do corpo."""
    return (m @ Vector((u, v, w, 1))).to_3d()


def sub(m, u=0.0, v=0.0, w=0.0, rot=(0, 0, 0)):
    """Referencial filho: deslocado e rodado (graus, X depois Y depois Z) dentro de `m`."""
    rx, ry, rz = (math.radians(a) for a in rot)
    r = Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
    return m @ Matrix.Translation(Vector((u, v, w))) @ r


# ======================================================================================
# Primitivas num referencial
# ======================================================================================
def lod(n, least):
    """Segmentos de uma primitiva: metade nas cópias "lo_" (robot_kit.py corre com DETAIL 0.5)."""
    import sys
    return max(least, int(round(n * getattr(sys.modules["__main__"], "DETAIL", 1.0))))


def mbox(p, role, m, size, radius=0.02, segments=2, taper=None):
    """Caixa arredondada centrada em `m`. `taper` = (kx, kz) encolhe o topo (+Y local)."""
    segments = lod(segments, 1)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for vert in bm.verts:
        kx, kz = taper if (taper and vert.co.y > 0) else (1.0, 1.0)
        vert.co = Vector((vert.co.x * size[0] * kx, vert.co.y * size[1], vert.co.z * size[2] * kz))
    r = min(radius, min(size) * 0.45)
    if r > 0.002:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r, segments=segments, profile=0.5,
                        affect="EDGES", clamp_overlap=True)
    p.add(role, bm, m)


def mtube(p, role, m, radius, length, detail=16, radius2=None, bevel=0.0, caps=True):
    """Cilindro ao longo do Y local de `m`, centrado."""
    detail = lod(detail, 6)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, segments=detail, radius1=radius,
                          radius2=radius if radius2 is None else radius2, depth=length)
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(math.radians(-90), 3, "X"))
    if bevel > 0 and caps:
        rims = [e for e in bm.edges if len(e.link_faces) == 2 and
                abs(e.link_faces[0].normal.dot(e.link_faces[1].normal)) < 0.5]
        bmesh.ops.bevel(bm, geom=rims, offset=bevel, segments=2, profile=0.5, affect="EDGES",
                        clamp_overlap=True)
    p.add(role, bm, m)


def mring(p, role, m, major, minor, detail=24, sides=6):
    """Toro à volta do Y local de `m`."""
    detail, sides = lod(detail, 8), lod(sides, 4)
    bm = bmesh.new()
    rows = []
    for i in range(detail):
        a = i / detail * math.tau
        row = []
        for j in range(sides):
            b = j / sides * math.tau
            r = major + minor * math.cos(b)
            row.append(bm.verts.new((r * math.cos(a), minor * math.sin(b), r * math.sin(a))))
        rows.append(row)
    for i in range(detail):
        for j in range(sides):
            a, b = rows[i][j], rows[(i + 1) % detail][j]
            c, d = rows[(i + 1) % detail][(j + 1) % sides], rows[i][(j + 1) % sides]
            bm.faces.new((a, d, c, b))
    p.add(role, bm, m)


def rod(p, role, a, b, radius, detail=10):
    """Cilindro de `a` a `b`."""
    a, b = Vector(a), Vector(b)
    mtube(p, role, frame((a + b) / 2, b - a), radius, (b - a).length, detail)


def piston(p, a, b, radius=0.022):
    """Atuador linear: corpo escuro de `a` até meio, haste de metal até `b`, olhais nas pontas."""
    a, b = Vector(a), Vector(b)
    mid = a.lerp(b, 0.55)
    rod(p, "dark", a, mid, radius, 10)
    rod(p, "metal", mid, b, radius * 0.5, 8)
    rod(p, "rubber", mid - (b - a).normalized() * 0.008, mid + (b - a).normalized() * 0.006, radius * 1.1, 10)
    for end in (a, b):
        mtube(p, "metal", axis_frame(end, "x"), radius * 0.9, radius * 1.6, 8)


def cable(p, points, radius=0.011):
    """Cabo de borracha que entra num conector em cada ponta."""
    pts = [Vector(q) for q in points]
    for a, b in zip(pts, pts[1:]):
        rod(p, "rubber", a, b, radius, 8)
    for q in pts[1:-1]:
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=4, radius=radius)
        p.add("rubber", bm, Matrix.Translation(q))
    for end, nxt in ((pts[0], pts[1]), (pts[-1], pts[-2])):
        mtube(p, "metal", frame(end, nxt - end), radius * 1.6, 0.02, 8)


def bolts(p, m, radius, count, size=0.013, role="metal", phase=0.0, proud=0.004):
    """Anel de parafusos sextavados à volta do Y local de `m`, virados para +Y local."""
    for i in range(count):
        a = phase + i / count * math.tau
        pos = at(m, math.cos(a) * radius, proud, math.sin(a) * radius)
        axis = at(m, 0, 1, 0) - at(m)
        mtube(p, role, frame(pos, axis), size, size * 0.9, 6)


def screw(p, m, u, w, size=0.009):
    """Parafuso escareado num painel: `m` com o Y local a sair da superfície."""
    mtube(p, "metal", sub(m, u, 0.0, w), size, 0.006, 6)


def vents(p, m, count, width, depth=0.012, spacing=0.03, height=0.012):
    """Ranhuras de ventilação escuras ao longo do V local de `m` (Z local = normal)."""
    for i in range(count):
        mbox(p, "dark", sub(m, 0, (i - (count - 1) / 2) * spacing, 0), (width, height, depth), 0.004, 1)


# ======================================================================================
# Formas curvas: torneados, painéis esféricos e cilíndricos, cápsulas
# ======================================================================================
def lathe(p, role, m, profile, detail=24, cap_bottom=False, cap_top=False, arc=(0.0, 360.0)):
    """Sólido de revolução à volta do Y local de `m`. `profile` é uma lista de (raio, altura)
    de baixo para cima; `arc` limita o ângulo (graus, 0 = +X local, -90 = frente)."""
    bm = bmesh.new()
    full = abs(arc[1] - arc[0]) >= 359.9
    steps = detail if full else max(2, int(detail * abs(arc[1] - arc[0]) / 360.0))
    count = steps if full else steps + 1
    rings = []
    for r, y in profile:
        ring = []
        for i in range(count):
            a = math.radians(arc[0] + (arc[1] - arc[0]) * i / steps)
            ring.append(bm.verts.new((r * math.cos(a), y, r * math.sin(a))))
        rings.append(ring)
    for lower, upper in zip(rings, rings[1:]):
        for i in range(steps):
            j = (i + 1) % count
            a, b, c, d = lower[i], lower[j], upper[j], upper[i]
            if len({a, b, c, d}) == 4:
                bm.faces.new((a, d, c, b))
    if full and cap_bottom and profile[0][0] > 1e-4:
        bm.faces.new(rings[0])
    if full and cap_top and profile[-1][0] > 1e-4:
        bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, m)


def capsule(p, role, m, radius, length, detail=16):
    """Cápsula ao longo do Y local de `m`: cilindro com as pontas em meia esfera."""
    half = max(0.0, length / 2 - radius)
    prof = [(0.0, -half - radius)]
    for i in range(1, 5):
        a = math.radians(-90 + i * 18)
        prof.append((radius * math.cos(a), -half + radius * math.sin(a)))
    for i in range(0, 5):
        a = math.radians(i * 18)
        prof.append((radius * math.cos(a), half + radius * math.sin(a)))
    prof.append((0.0, half + radius))
    lathe(p, role, m, prof, detail)


def dome(p, role, m, radius, height=None, detail=20, rings=6, base=True):
    """Cúpula (meia esfera, achatada por `height`) sobre o plano XZ local, virada para +Y."""
    h = radius if height is None else height
    prof = [(radius, 0.0)]
    for i in range(1, rings):
        a = math.radians(90 * i / rings)
        prof.append((radius * math.cos(a), h * math.sin(a)))
    prof.append((0.0, h))
    lathe(p, role, m, prof, detail, cap_bottom=base)


def _shell_panel(p, role, m, point, u_range, v_range, thickness, steps=(8, 6), inward=None):
    """Painel curvo com espessura: `point(u, v, depth)` dá a superfície (depth 0 = fora)."""
    bm = bmesh.new()
    nu, nv = steps
    outer, inner = [], []
    for i in range(nu + 1):
        u = u_range[0] + (u_range[1] - u_range[0]) * i / nu
        orow, irow = [], []
        for j in range(nv + 1):
            v = v_range[0] + (v_range[1] - v_range[0]) * j / nv
            orow.append(bm.verts.new(point(u, v, 0.0)))
            irow.append(bm.verts.new(point(u, v, thickness)))
        outer.append(orow)
        inner.append(irow)
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((outer[i][j], outer[i + 1][j], outer[i + 1][j + 1], outer[i][j + 1]))
            bm.faces.new((inner[i][j], inner[i][j + 1], inner[i + 1][j + 1], inner[i + 1][j]))
    for i in range(nu):
        bm.faces.new((outer[i][0], inner[i][0], inner[i + 1][0], outer[i + 1][0]))
        bm.faces.new((outer[i][nv], outer[i + 1][nv], inner[i + 1][nv], inner[i][nv]))
    for j in range(nv):
        bm.faces.new((outer[0][j], outer[0][j + 1], inner[0][j + 1], inner[0][j]))
        bm.faces.new((outer[nu][j], inner[nu][j], inner[nu][j + 1], outer[nu][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, m)


def sphere_panel(p, role, m, radius, lat, lon, thickness=0.03, steps=(8, 6), gap=0.0):
    """Painel de uma esfera à volta de `m`: `lat` e `lon` em graus (lon 0 = +X, -90 = frente).
    `gap` encolhe o painel nas bordas para deixar a junta escura entre vizinhos."""
    g = math.degrees(gap / max(radius, 1e-4))
    la = (math.radians(lat[0] + g), math.radians(lat[1] - g))
    lo = (math.radians(lon[0] + g), math.radians(lon[1] - g))

    def point(u, v, depth):
        r = radius - depth
        return Vector((r * math.cos(v) * math.cos(u), r * math.sin(v), r * math.cos(v) * math.sin(u)))
    _shell_panel(p, role, m, point, lo, la, thickness, steps)


def cyl_panel(p, role, m, radius, height, lon, thickness=0.03, steps=(10, 1), gap=0.0, radius_top=None):
    """Painel de um cilindro (ou cone, com `radius_top`) à volta do Y local de `m`, centrado em
    altura; `lon` em graus (0 = +X, -90 = frente)."""
    g = math.degrees(gap / max(radius, 1e-4))
    lo = (math.radians(lon[0] + g), math.radians(lon[1] - g))
    top = radius if radius_top is None else radius_top

    def point(u, v, depth):
        k = (v + height / 2) / height if height > 0 else 0.0
        r = radius + (top - radius) * k - depth
        return Vector((r * math.cos(u), v, r * math.sin(u)))
    _shell_panel(p, role, m, point, lo, (-height / 2 + gap / 2, height / 2 - gap / 2), thickness, steps)


# ======================================================================================
# Marcações e pequenos equipamentos: série, aviso, etiqueta, porta de carga, conector
# ======================================================================================
SEGMENTS = {
    "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd",
    "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g",
}


def serial(p, m, text, height=0.03, role="dark", depth=0.004):
    """Número de série em sete segmentos, em relevo sobre a superfície (Y local = normal,
    X local = leitura, Z local = para cima no texto)."""
    w = height * 0.5
    t = height * 0.14
    x = -(len(text) - 1) * (w + t * 2) / 2
    spots = {"a": (0, 1), "g": (0, 0), "d": (0, -1)}
    for ch in text:
        for s in SEGMENTS.get(ch, ""):
            if s in spots:
                cx, cy = spots[s]
                mbox(p, role, sub(m, x, depth / 2, cy * height / 2), (w, depth, t), 0.0, 1)
            else:
                sx = -1 if s in "ef" else 1
                sy = 1 if s in "bf" else -1
                mbox(p, role, sub(m, x + sx * w / 2, depth / 2, sy * height / 4), (t, depth, height / 2), 0.0, 1)
        x += w + t * 2


def warning(p, m, size=0.05, depth=0.004):
    """Triângulo de aviso: placa amarela com a margem e o ponto de exclamação escuros."""
    bm = bmesh.new()
    pts = [(0.0, size * 0.55), (-size * 0.5, -size * 0.35), (size * 0.5, -size * 0.35)]
    bottom = [bm.verts.new((x, 0.0, z)) for x, z in pts]
    top = [bm.verts.new((x, depth, z)) for x, z in pts]
    bm.faces.new(bottom)
    bm.faces.new(list(reversed(top)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((bottom[i], top[i], top[j], bottom[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add("hazard", bm, m)
    mbox(p, "dark", sub(m, 0, depth + 0.001, size * 0.06), (size * 0.09, 0.002, size * 0.32), 0.0, 1)
    mbox(p, "dark", sub(m, 0, depth + 0.001, -size * 0.2), (size * 0.09, 0.002, size * 0.08), 0.0, 1)


def inspection_label(p, m, width=0.07, height=0.04):
    """Etiqueta de inspeção: autocolante claro com linhas de texto e um código quadrado."""
    mbox(p, "label", m, (width, 0.003, height), 0.002, 1)
    for i in range(3):
        mbox(p, "dark", sub(m, -width * 0.12, 0.002, height * (0.28 - i * 0.24)), (width * 0.55, 0.0015, height * 0.08), 0.0, 1)
    mbox(p, "dark", sub(m, width * 0.3, 0.002, 0), (height * 0.55, 0.0015, height * 0.55), 0.0, 1)


def charging_port(p, m, width=0.05, height=0.03):
    """Porta de carga embutida: moldura, cavidade escura e dois pinos de metal."""
    mbox(p, "trim", m, (width + 0.014, 0.006, height + 0.014), 0.004, 1)
    mbox(p, "rubber", sub(m, 0, 0.002, 0), (width, 0.006, height), 0.004, 1)
    for u in (-1, 1):
        mtube(p, "metal", sub(m, u * width * 0.22, 0.004, 0), height * 0.16, 0.006, 8)


def connector(p, m, radius=0.018):
    """Conector redondo embutido, com o entalhe de chave."""
    mtube(p, "metal", m, radius * 1.35, 0.008, 14)
    mtube(p, "rubber", sub(m, 0, 0.002, 0), radius, 0.008, 14)
    mbox(p, "metal", sub(m, 0, 0.004, radius * 0.75), (radius * 0.35, 0.006, radius * 0.4), 0.0, 1)


def servo(p, m, radius=0.035, length=0.05, bolt_count=3):
    """Motor: lata escura, tampa de metal e parafusos na tampa (eixo Y local)."""
    mtube(p, "dark", m, radius, length, 14, bevel=0.004)
    cap = sub(m, 0, length / 2 + 0.003, 0)
    mtube(p, "metal", cap, radius * 0.8, 0.006, 14)
    bolts(p, cap, radius * 0.55, bolt_count, size=radius * 0.13, proud=0.004)


def boot(p, m, radius, length):
    """Fole de borracha que protege cabos numa articulação (eixo Y local)."""
    lathe(p, "rubber", m, [(radius, -length / 2), (radius * 1.15, -length / 4), (radius * 0.95, 0.0),
                           (radius * 1.15, length / 4), (radius, length / 2)], 12)


# ======================================================================================
# Articulações
# ======================================================================================
def hinge(p, m, width, radius, fork_len=0.1, fork_thick=0.024, bolt_count=4, fork_role="dark", cap=True):
    """Dobradiça ao longo do X local de `m`: garfo de duas faces, cilindro central, eixo e
    tampas de rolamento com parafusos. O garfo pendura para +Y local (para o membro de cima)."""
    x = sub(m, rot=(0, 0, -90))  # Y local do cilindro = X de `m`
    mtube(p, "dark", x, radius, width, 16, bevel=0.006)
    mtube(p, "metal", x, radius * 0.34, width + fork_thick * 2 + 0.03, 10)
    for side in (-1, 1):
        cheek_x = side * (width / 2 + fork_thick / 2 + 0.004)
        mbox(p, fork_role, sub(m, cheek_x, fork_len * 0.45, 0), (fork_thick, fork_len + radius, radius * 2.0), 0.012)
        if cap:
            face = sub(m, cheek_x + side * (fork_thick / 2 + 0.006), 0, 0, rot=(0, 0, -90 * side))
            mtube(p, "metal", face, radius * 0.62, 0.012, 14)
            if bolt_count:
                bolts(p, face, radius * 0.42, bolt_count, size=radius * 0.1, proud=0.008)


def bearing(p, m, radius, width, bolt_count=6, seal=True):
    """Rolamento ao longo do Y local de `m`: anel escuro, tampa, parafusos e vedante."""
    mtube(p, "dark", m, radius, width, 20, bevel=0.006)
    mtube(p, "metal", sub(m, 0, width / 2 + 0.004, 0), radius * 0.72, 0.012, 18)
    bolts(p, sub(m, 0, width / 2 + 0.008, 0), radius * 0.86, bolt_count, size=max(0.009, radius * 0.1))
    mtube(p, "metal", sub(m, 0, width / 2 + 0.012, 0), radius * 0.3, 0.02, 6)
    if seal:
        mring(p, "rubber", sub(m, 0, -width / 2 - 0.004, 0), radius * 0.94, 0.012, 20, 5)


# ======================================================================================
# Mãos e pés
# ======================================================================================
def finger(p, m, lengths, bends, width=0.03, role="dark", tip="metal"):
    """Dedo de três falanges ao longo de -Y local, dobrando à volta do X local para +Z local.
    Cada junta tem o seu pino."""
    cur = m
    for i, (length, bend) in enumerate(zip(lengths, bends)):
        cur = sub(cur, rot=(-bend, 0, 0))
        mtube(p, "metal", sub(cur, rot=(0, 0, 90)), width * 0.34, width * 1.25, 8)
        mbox(p, tip if i == len(lengths) - 1 else role, sub(cur, 0, -length / 2, 0), (width, length * 0.92, width * 0.95), 0.008, 1)
        cur = sub(cur, 0, -length, 0)


def hand(p, m, fingers=3, scale=1.0, curl=1.0, armor="shell"):
    """Mão industrial em `m` (Y local para o pulso, -Y para os dedos, +Z local para a palma):
    placa de palma, blocos de dedo, atuadores, blindagem nas costas e um polegar oposto."""
    s = scale
    mbox(p, "dark", m, (0.1 * s, 0.075 * s, 0.07 * s), 0.014)
    mbox(p, armor, sub(m, 0, 0.004, -0.043 * s), (0.105 * s, 0.07 * s, 0.022 * s), 0.01)
    screw(p, sub(m, 0, 0.004, -0.055 * s, rot=(-90, 0, 0)), 0.03 * s, 0.018 * s, 0.006)
    screw(p, sub(m, 0, 0.004, -0.055 * s, rot=(-90, 0, 0)), -0.03 * s, 0.018 * s, 0.006)
    span = 0.1 * s
    for i in range(fingers):
        u = (i - (fingers - 1) / 2) * span / fingers
        base = sub(m, u, -0.04 * s, 0.006 * s)
        mbox(p, "metal", base, (span / fingers * 0.8, 0.018 * s, 0.05 * s), 0.006, 1)
        finger(p, sub(base, 0, -0.008 * s, 0), (0.042 * s, 0.034 * s, 0.028 * s),
               (18 * curl, 32 * curl, 28 * curl), width=span / fingers * 0.9)
        # Tendon actuator in the palm, one per finger.
        rod(p, "metal", at(m, u, 0.022 * s, 0.037 * s), at(m, u, -0.03 * s, 0.037 * s), 0.0045 * s, 6)
    thumb = sub(m, -0.04 * s, -0.012 * s, 0.04 * s, rot=(0, 0, 38))
    mbox(p, "metal", thumb, (0.03 * s, 0.022 * s, 0.03 * s), 0.006, 1)
    finger(p, sub(thumb, 0, -0.01 * s, 0.005 * s, rot=(-25, 0, 0)), (0.034 * s, 0.028 * s), (10 * curl, 30 * curl), width=0.03 * s)


def foot(p, m, length=0.42, width=0.26, out=1, toes=2, armor="shell", heel="trim"):
    """Pé em camadas em `m` (origem no chão, sob o tornozelo): sola de borracha, chapa de metal,
    blindagem de cor, calcanhar, dedos articulados e estabilizadores."""
    front = -length * 0.62
    back = length * 0.38
    cz = (front + back) / 2
    mbox(p, "rubber", sub(m, 0, 0.016, cz), (width, 0.032, length), 0.012, 2)
    mbox(p, "metal", sub(m, 0, 0.044, cz + 0.01), (width * 0.94, 0.024, length * 0.9), 0.008, 1)
    mbox(p, armor, sub(m, 0, 0.082, cz + 0.05), (width * 0.76, 0.056, length * 0.5), 0.026)
    mbox(p, heel, sub(m, 0, 0.075, back - 0.05), (width * 0.72, 0.07, 0.085), 0.024)
    mbox(p, "dark", sub(m, 0, 0.115, cz + 0.04), (width * 0.4, 0.024, length * 0.3), 0.008, 1)
    toe_w = width * 0.9 / toes
    hinge_z = front + 0.13
    mtube(p, "metal", sub(m, 0, 0.06, hinge_z, rot=(0, 0, 90)), 0.013, width * 0.92, 8)
    for i in range(toes):
        u = (i - (toes - 1) / 2) * (toe_w + 0.008)
        mbox(p, armor, sub(m, u, 0.062, front + 0.065, rot=(6, 0, 0)), (toe_w, 0.048, 0.12), 0.018)
    for side, k in ((out, 1.0), (-out, 0.7)):
        mbox(p, "dark", sub(m, side * (width / 2 + 0.012), 0.05, cz), (0.03, 0.05 * k, length * 0.46 * k), 0.012)
        screw(p, sub(m, side * (width / 2 + 0.028), 0.05, cz, rot=(0, 0, -90 * side)), 0, 0, 0.007)


# ======================================================================================
# BIT v2: o robô de série do circuito, reconstruído como máquina.
# Silhueta: cabeça-sensor larga e horizontal, ombros baixos e fortes, antebraço esquerdo
# grande com mão de três dedos, canhão integrado no antebraço direito, pernas curtas e pés
# largos. 4,7 cabeças de altura.
# ======================================================================================
# BIT v3 é 8 cm mais alto: a coluna (entre a bacia e o peito) cresceu; tudo o que está acima
# da cintura sobe LIFT.
LIFT = 0.08
BIT = {
    "hip": Vector((0.165, 0.64, 0.0)),
    "muzzle": Vector((0.44, 0.76 + LIFT, -0.9)),
    "elbow_r": Vector((0.49, 0.99 + LIFT, -0.02)),
    "elbow_l": Vector((-0.5, 0.99 + LIFT, 0.0)),
    "wrist_l": Vector((-0.53, 0.72 + LIFT, -0.1)),
    "shoulder_y": 1.27 + LIFT,
}
HEAD_C = Vector((0.0, 1.725 + LIFT, 0.0))


class Lifted:
    """Uma peça vista mais acima: tudo o que se lhe junta sobe `dy` (o tronco por cima da
    cintura, desenhado nas medidas antigas)."""

    def __init__(self, part, dy):
        self.part = part
        self.lift = Matrix.Translation((0, dy, 0))

    def add(self, role, bm, matrix):
        self.part.add(role, bm, self.lift @ matrix)

    def __getattr__(self, name):
        return getattr(self.part, name)
HEAD_SIZE = (0.64, 0.36, 0.5)
SCREEN = (0.44, 0.19)


def bit_head(p):
    c = HEAD_C
    w, h, d = HEAD_SIZE
    top = c.y + h / 2
    HEADS["bit2_head"] = {"top": round(top + 0.03, 3), "center": round(c.y, 3), "aspect": round(SCREEN[0] / SCREEN[1], 3)}
    base = Matrix.Translation(c)
    # Estrutura interna escura, visível nas fendas entre painéis.
    mbox(p, "dark", sub(base, 0, 0, 0.02), (w - 0.07, h - 0.05, d - 0.11), 0.05, 2)
    # Painéis exteriores separados.
    mbox(p, "shell", sub(base, 0, h / 2 - 0.012, 0.03), (w - 0.02, 0.05, d - 0.1), 0.03)          # tampo
    for side in (-1, 1):
        mbox(p, "shell", sub(base, side * (w / 2 - 0.022), -0.005, 0.04), (0.045, h - 0.07, d - 0.14), 0.025)  # ilhargas
    mbox(p, "shell", sub(base, 0, 0.0, d / 2 - 0.02), (w - 0.1, h - 0.08, 0.045), 0.025)            # nuca
    mbox(p, "dark", sub(base, 0, -h / 2 + 0.018, 0.02), (w - 0.1, 0.03, d - 0.12), 0.012, 1)       # fundo
    # Frente: pala por cima do ecrã, queixo e montantes, em volta de um ecrã recuado.
    front = c.z - d / 2
    mbox(p, "trim", sub(base, 0, h / 2 - 0.045, -d / 2 + 0.045, rot=(-8, 0, 0)), (w + 0.02, 0.075, 0.1), 0.03)
    mbox(p, "shell", sub(base, 0, -h / 2 + 0.042, -d / 2 + 0.05), (w - 0.04, 0.06, 0.08), 0.026)
    for side in (-1, 1):
        mbox(p, "shell", sub(base, side * (SCREEN[0] / 2 + 0.05), -0.012, -d / 2 + 0.05), (0.07, h - 0.14, 0.08), 0.022)
    # Poço do ecrã, anel de retenção e o ecrã 4 cm atrás da moldura.
    mbox(p, "dark", sub(base, 0, -0.012, -d / 2 + 0.085), (SCREEN[0] + 0.04, SCREEN[1] + 0.04, 0.05), 0.012, 1)
    ring_m = sub(base, 0, -0.012, -d / 2 + 0.045)
    for dy in (-1, 1):
        mbox(p, "metal", sub(ring_m, 0, dy * (SCREEN[1] / 2 + 0.008), 0), (SCREEN[0] + 0.03, 0.012, 0.012), 0.004, 1)
    for dx in (-1, 1):
        mbox(p, "metal", sub(ring_m, dx * (SCREEN[0] / 2 + 0.008), 0, 0), (0.012, SCREEN[1] + 0.03, 0.012), 0.004, 1)
    p.screen((c.x, c.y - 0.012, front + 0.055), SCREEN, bulge=0.012)
    # Parafusos: cantos do tampo e das ilhargas.
    top_m = sub(base, 0, h / 2 + 0.014, 0.03)
    for u in (-1, 1):
        for wv in (-1, 1):
            screw(p, top_m, u * (w / 2 - 0.06), wv * ((d - 0.1) / 2 - 0.04))
    for side in (-1, 1):
        side_m = sub(base, side * (w / 2 + 0.002), -0.005, 0.04, rot=(0, 0, -90 * side))
        for wv in (-1, 1):
            screw(p, side_m, 0.0, wv * 0.15)
    # Faixa de equipa no tampo: lê-se de cima, no meio da arena.
    mbox(p, "team", sub(base, 0, h / 2 + 0.016, 0.0), (0.09, 0.012, d - 0.2), 0.004, 1)
    # Telémetro no lado direito: suporte, tubo da lente, aro e lente com luz.
    mount = sub(base, w / 2 + 0.03, 0.03, -0.06)
    mbox(p, "dark", mount, (0.05, 0.11, 0.13), 0.014)
    screw(p, sub(mount, 0.028, 0, 0, rot=(0, 0, -90)), 0.03, 0.03, 0.007)
    screw(p, sub(mount, 0.028, 0, 0, rot=(0, 0, -90)), -0.03, -0.03, 0.007)
    lens = sub(base, w / 2 + 0.06, 0.04, -0.13, rot=(-90, 0, 0))
    mtube(p, "trim", lens, 0.042, 0.1, 16, bevel=0.006)
    mtube(p, "metal", sub(lens, 0, 0.053, 0), 0.034, 0.012, 16)
    mtube(p, "screen", sub(lens, 0, 0.057, 0), 0.03, 0.006, 16)
    mring(p, "dark", sub(lens, 0, 0.061, 0), 0.02, 0.005, 16, 4)
    mtube(p, "glow", sub(lens, 0, 0.061, 0), 0.011, 0.004, 12)
    # Lidar no tampo, à esquerda, e antena de sinal atrás à direita.
    lid = sub(base, -0.15, h / 2 + 0.035, 0.07)
    mtube(p, "dark", lid, 0.07, 0.045, 18, bevel=0.008)
    mring(p, "glow", sub(lid, 0, 0.0, 0), 0.071, 0.006, 22, 4)
    mtube(p, "metal", sub(lid, 0, 0.03, 0), 0.052, 0.018, 16, bevel=0.004)
    ant = Vector((0.19, top + 0.01, 0.15))
    mtube(p, "metal", Matrix.Translation(ant + Vector((0, 0.012, 0))), 0.028, 0.03, 10, bevel=0.005)
    rod(p, "dark", ant + Vector((0, 0.02, 0)), ant + Vector((0.02, 0.22, 0.02)), 0.008, 6)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=5, radius=0.022)
    p.add("glow", bm, Matrix.Translation(ant + Vector((0.02, 0.235, 0.02))))
    # Número de série e etiqueta de inspeção na nuca.
    nape = c.z + d / 2 + 0.003
    serial(p, plane((0.13, c.y - 0.07, nape), (0, 0, 1), (1, 0, 0)), "01", 0.04)
    inspection_label(p, plane((-0.12, c.y + 0.05, nape), (0, 0, 1), (1, 0, 0)), 0.09, 0.05)
    # LED de estado e microfone no lado esquerdo.
    left = sub(base, -w / 2 - 0.004, 0.06, -0.1, rot=(0, 0, 90))
    mbox(p, "glow", left, (0.03, 0.012, 0.018), 0.004, 1)
    for i in range(3):
        mbox(p, "dark", sub(base, -w / 2 - 0.002, -0.06 + i * 0.022, 0.05), (0.012, 0.01, 0.06), 0.003, 1)


def bit_torso(p, with_neck=True):
    base = p
    p = Lifted(base, LIFT)
    if with_neck:
        # --- pescoço: placas de montagem, veio, rolamento, vedante, conduta e batente ---
        neck_y0, neck_y1 = 1.39, 1.535
        mbox(p, "dark", Matrix.Translation((0, neck_y0 + 0.012, 0.02)), (0.27, 0.024, 0.24), 0.01, 1)
        mbox(p, "dark", Matrix.Translation((0, neck_y1, 0.02)), (0.28, 0.02, 0.25), 0.01, 1)
        mtube(p, "metal", Matrix.Translation((0, (neck_y0 + neck_y1) / 2, 0.02)), 0.05, neck_y1 - neck_y0, 14)
        mring(p, "metal", Matrix.Translation((0, 1.49, 0.02)), 0.085, 0.015, 22, 5)
        mtube(p, "rubber", Matrix.Translation((0, 1.452, 0.02)), 0.078, 0.036, 18)
        bolts(p, Matrix.Translation((0, neck_y0 + 0.024, 0.02)), 0.105, 6, size=0.012)
        mbox(p, "dark", Matrix.Translation((0.075, neck_y0 + 0.04, -0.055)), (0.025, 0.03, 0.025), 0.005, 1)
        cable(p, [(0.08, 1.41, 0.12), (0.1, 1.47, 0.14), (0.09, 1.53, 0.13)], 0.012)
    # --- chassis do tronco ---
    chest = Vector((0, 1.16, 0.02))
    mbox(p, "dark", Matrix.Translation(chest), (0.58, 0.46, 0.42), 0.05)
    # Blindagem: peito superior, duas placas centrais à volta do núcleo, abdómen, ilhargas, costas.
    mbox(p, "shell", sub(Matrix.Translation((0, 1.325, -0.2)), rot=(-10, 0, 0)), (0.64, 0.15, 0.08), 0.035)
    for side in (-1, 1):
        plate = Matrix.Translation((side * 0.19, 1.13, -0.215))
        mbox(p, "shell", plate, (0.2, 0.2, 0.07), 0.028)
        screw(p, sub(plate, 0, 0, -0.037, rot=(-90, 0, 0)), side * 0.06, 0.07)
        screw(p, sub(plate, 0, 0, -0.037, rot=(-90, 0, 0)), side * 0.06, -0.07)
    serial(p, plane((-0.19, 1.13, -0.2505), (0, 0, -1), (-1, 0, 0)), "01", 0.034)
    mbox(p, "trim", sub(Matrix.Translation((0, 0.975, -0.19)), rot=(8, 0, 0)), (0.46, 0.1, 0.07), 0.03)
    for side in (-1, 1):
        mbox(p, "shell", Matrix.Translation((side * 0.315, 1.08, 0.02)), (0.05, 0.2, 0.34), 0.022)
    vents(p, Matrix.Translation((0.342, 1.085, 0.06)), 4, 0.012, depth=0.1, spacing=0.035)
    back = Matrix.Translation((0, 1.16, 0.255))
    mbox(p, "shell", back, (0.5, 0.36, 0.06), 0.03)
    # --- núcleo no peito: moldura de proteção, anel de retenção e a célula de energia ---
    core = Matrix.Translation((0, 1.13, -0.2))
    mbox(p, "dark", core, (0.16, 0.18, 0.06), 0.012, 1)
    for dy in (-1, 1):
        mbox(p, "trim", sub(core, 0, dy * 0.098, -0.03), (0.17, 0.022, 0.04), 0.008)
    cell = sub(core, 0, 0, -0.03, rot=(90, 0, 0))
    mring(p, "metal", cell, 0.056, 0.01, 20, 5)
    mtube(p, "glow", sub(cell, 0, -0.004, 0), 0.046, 0.012, 18)
    mtube(p, "dark", sub(cell, 0, -0.012, 0), 0.02, 0.012, 10)
    # --- mochila: célula de reserva num quadro, com tampa de manutenção ---
    pack = Matrix.Translation((0, 1.18, 0.34))
    mbox(p, "dark", pack, (0.36, 0.3, 0.1), 0.02)
    mbox(p, "trim", sub(pack, 0, 0.0, 0.055), (0.3, 0.24, 0.035), 0.016)
    for u in (-1, 1):
        for v in (-1, 1):
            screw(p, sub(pack, u * 0.125, v * 0.095, 0.074, rot=(90, 0, 0)), 0, 0)
    mbox(p, "glow", sub(pack, 0.1, 0.13, 0.03), (0.05, 0.018, 0.03), 0.005, 1)
    for u in (-1, 1):
        mbox(p, "dark", sub(pack, u * 0.2, 0, -0.01), (0.03, 0.26, 0.07), 0.01)
        mbox(p, "dark", sub(pack, u * 0.11, 0.18, 0.02), (0.025, 0.06, 0.025), 0.006, 1)
    mbox(p, "metal", sub(pack, 0, 0.21, 0.02), (0.25, 0.024, 0.03), 0.01, 1)
    warning(p, plane((-0.05, 1.22, 0.4125), (0, 0, 1), (1, 0, 0)), 0.06)
    charging_port(p, plane((-0.3405, 1.08, 0.09), (-1, 0, 0), (0, 0, 1)), 0.05, 0.03)
    # --- quadro do tronco à vista: montantes nos cantos, costelas com ventilação nas ilhargas,
    # aletas de arrefecimento e os cabos da mochila ao núcleo ---
    for sx in (-1, 1):
        for sz in (-1, 1):
            mbox(p, "metal", Matrix.Translation((sx * 0.287, 1.16, 0.02 + sz * 0.205)), (0.024, 0.44, 0.024), 0.006, 1)
        for i in range(4):
            y = 0.99 + i * 0.075
            mbox(p, "dark", Matrix.Translation((sx * 0.296, y, -0.1)), (0.018, 0.018, 0.12), 0.004, 1)
        fins = Matrix.Translation((sx * 0.33, 1.25, -0.06))
        for k in range(5):
            mbox(p, "metal", sub(fins, 0, -0.06 + k * 0.03, 0), (0.03, 0.008, 0.11), 0.002, 1)
        cable(p, [(sx * 0.12, 1.08, 0.3), (sx * 0.2, 1.02, 0.26), (sx * 0.22, 1.02, 0.0), (sx * 0.1, 1.05, -0.2)], 0.009)
    # Clavículas: viga do esterno ao suporte de cada ombro, com o atuador por baixo.
    for sx in (-1, 1):
        a, b = Vector((sx * 0.08, 1.36, -0.12)), Vector((sx * 0.33, BIT["shoulder_y"] - LIFT + 0.05, -0.06))
        rod(p, "dark", a, b, 0.022, 10)
        piston(p, a + Vector((0, -0.07, 0.0)), b + Vector((0, -0.07, 0.0)), 0.012)
        bolts(p, sub(axis_frame(b, "-x" if sx > 0 else "x"), 0, 0.012, 0), 0.016, 4, size=0.005, proud=0.002)
    # --- coluna (8 cm mais alta): placa de baixo na bacia, motor de guinada com tampa aparafusada,
    # dois atuadores (arfagem à frente, rolamento atrás), fole e cabos pelo centro ---
    top = 0.93 + LIFT
    mtube(base, "dark", Matrix.Translation((0, (0.78 + top) / 2, 0.02)), 0.12, top - 0.78, 20)
    yaw = Matrix.Translation((0, top - 0.03, 0.02))
    mtube(base, "dark", yaw, 0.16, 0.05, 24, bevel=0.006)
    mring(base, "metal", sub(yaw, 0, 0.028, 0), 0.175, 0.016, 26, 5)
    bolts(base, sub(yaw, 0, 0.034, 0), 0.165, 8, size=0.011, phase=0.2)
    for i in range(5):
        mring(base, "rubber", Matrix.Translation((0, 0.8 + i * 0.03, 0.02)), 0.132, 0.015, 22, 5)
    mtube(base, "metal", Matrix.Translation((0, 0.8, 0.02)), 0.15, 0.02, 20)
    for sz, sx in ((-1, 0.0), (1, 0.0)):
        for u in (-1, 1):
            piston(base, (u * 0.09, 0.78, 0.02 + sz * 0.14), (u * 0.11, top - 0.05, 0.02 + sz * 0.15), 0.016)
    for dx in (-0.03, 0.0, 0.03):
        cable(base, [(dx, 0.77, 0.02), (dx * 2.5, (0.78 + top) / 2, 0.17), (dx, top - 0.01, 0.02)], 0.009)
    # --- bacia: bloco rígido (como nos humanoides reais) com o motor de guinada de cada anca
    # por baixo, nas asas laterais; as ancas ficam a ±0,165 m (cerca de 0,19 da altura) para o
    # peso passar de um pé para o outro sem balançar o corpo todo ---
    p = base
    hip_x = BIT["hip"].x
    pelvis = Matrix.Translation((0, 0.738, 0.0))
    mbox(p, "dark", pelvis, (0.3, 0.12, 0.26), 0.03)
    mbox(p, "trim", sub(pelvis, 0, -0.012, -0.142, rot=(8, 0, 0)), (0.22, 0.11, 0.04), 0.018)
    mbox(p, "team", sub(pelvis, 0, 0.012, -0.164, rot=(8, 0, 0)), (0.12, 0.024, 0.01), 0.004, 1)
    for u in (-1, 1):
        screw(p, sub(pelvis, u * 0.085, -0.03, -0.16, rot=(-82, 0, 0)), 0, 0)
    mbox(p, "shell", sub(pelvis, 0, 0.0, 0.142), (0.2, 0.09, 0.035), 0.014)
    for side in (-1, 1):
        wing = Matrix.Translation((side * (hip_x - 0.005), 0.748, 0.0))
        mbox(p, "dark", wing, (0.1, 0.04, 0.17), 0.012)
        drum = Matrix.Translation((side * hip_x, 0.705, 0.0))
        mtube(p, "dark", drum, 0.062, 0.05, 20, bevel=0.005)
        mring(p, "metal", sub(drum, 0, -0.026, 0), 0.058, 0.008, 20, 4)
        bolts(p, sub(wing, 0, 0.02, 0, rot=(0, 0, 0)), 0.06, 4, size=0.009, phase=0.4)
        # Cabo do tronco até à anca: entra num conector na asa da bacia.
        cable(p, [(side * 0.06, 0.79, 0.12), (side * 0.13, 0.775, 0.135), (side * (hip_x + 0.03), 0.752, 0.085)], 0.01)
        connector(p, sub(Matrix.Translation((side * (hip_x + 0.03), 0.752, 0.085)), rot=(-90, 0, 0)), 0.013)
    # --- suportes dos ombros: caixa com o motor de arfagem (cubo e tampa aparafusada) ---
    sy = BIT["shoulder_y"]
    for side in (-1, 1):
        mbox(p, "dark", Matrix.Translation((side * 0.35, sy, 0.01)), (0.07, 0.17, 0.19), 0.018)
        servo(p, axis_frame((side * 0.33, sy + 0.1, -0.06), "x" if side > 0 else "-x"), 0.035, 0.05, 4)
        # Cabo da mochila ao ombro: entra pelo centro do eixo (veio oco), sem partir ao rodar.
        cable(p, [(side * 0.15, sy + 0.04, 0.34), (side * 0.3, sy + 0.1, 0.2), (side * 0.38, sy + 0.04, 0.09), (side * 0.43, sy, 0.01)], 0.011)


def bit_shoulder(p, side):
    y = BIT["shoulder_y"]
    # Rolamento no suporte do tronco (eixo X), tambor que roda, e o garfo do braço por baixo.
    bearing(p, axis_frame((side * 0.4, y, 0.01), "x" if side > 0 else "-x"), 0.105, 0.035, 6)
    drum = axis_frame((side * 0.465, y, 0.01), "x")
    mtube(p, "trim", drum, 0.082, 0.08, 18, bevel=0.01)
    mring(p, "dark", sub(drum, 0, side * 0.03, 0), 0.083, 0.008, 18, 4)
    # Garfo de abdução (pino ao longo de Z), duas faces à frente e atrás do olhal do braço.
    pin = Vector((side * 0.47, y - 0.12, 0.01))
    for dz in (-1, 1):
        mbox(p, "dark", Matrix.Translation(pin + Vector((0, 0.055, dz * 0.052))), (0.07, 0.13, 0.022), 0.01)
    mtube(p, "metal", axis_frame(pin, "z"), 0.016, 0.14, 8)
    for dz in (-1, 1):
        mtube(p, "metal", axis_frame(pin + Vector((0, 0, dz * 0.068)), "z" if dz > 0 else "-z"), 0.026, 0.01, 10)
    # Batente de rotação: um bloco no suporte e um pino que o tambor encontra no fim do curso.
    mbox(p, "dark", Matrix.Translation((side * 0.395, y + 0.1, 0.085)), (0.03, 0.035, 0.03), 0.006, 1)
    mtube(p, "metal", axis_frame((side * 0.43, y + 0.09, 0.085), "x"), 0.008, 0.04, 8)
    # Ombreira em duas placas (tampo e aba de fora), presas ao tambor por suportes internos:
    # tapa o rolamento por cima e por fora, e deixa-o à vista de frente e de trás.
    mbox(p, "dark", Matrix.Translation((side * 0.47, y + 0.1, 0.01)), (0.06, 0.07, 0.1), 0.01, 1)
    mbox(p, "dark", Matrix.Translation((side * 0.55, y, 0.01)), (0.09, 0.05, 0.06), 0.01, 1)
    cap = sub(Matrix.Translation((side * 0.5, y + 0.155, 0.01)), rot=(0, 0, -side * 10))
    mbox(p, "shell", cap, (0.27, 0.07, 0.33), 0.035)
    mbox(p, "team", sub(cap, 0, 0.038, 0), (0.08, 0.01, 0.22), 0.004, 1)
    for wv in (-1, 1):
        screw(p, sub(cap, 0, 0.036, 0), -side * 0.08, wv * 0.12)
    flap = sub(Matrix.Translation((side * 0.625, y + 0.035, 0.01)), rot=(0, 0, -side * 16))
    mbox(p, "shell", flap, (0.06, 0.19, 0.31), 0.03)
    mbox(p, "trim", sub(flap, 0, -0.105, 0), (0.07, 0.035, 0.32), 0.014)
    for wv in (-1, 1):
        screw(p, sub(flap, side * 0.031, 0.03, 0, rot=(0, 0, -90 * side)), 0.0, wv * 0.1)


def bit_upper_arm(p, side, elbow):
    y = BIT["shoulder_y"]
    pin = Vector((side * 0.47, y - 0.12, 0.01))
    # Olhal no garfo do ombro, osso escuro, servo e duas placas de blindagem.
    mtube(p, "dark", axis_frame(pin, "z"), 0.032, 0.075, 12)
    rod(p, "dark", pin, elbow + Vector((0, 0.06, 0)), 0.04, 10)
    servo = axis_frame(pin.lerp(elbow, 0.45) + Vector((0, 0, 0.05)), "x")
    mtube(p, "dark", servo, 0.034, 0.06, 12)
    mtube(p, "metal", sub(servo, 0, 0.034, 0), 0.02, 0.01, 10)
    arm = frame(pin.lerp(elbow, 0.5), elbow - pin)
    mbox(p, "shell", sub(arm, 0, 0.0, 0.058), (0.13, 0.11, 0.035), 0.014)
    mbox(p, "trim", sub(arm, side * 0.07, 0.0, 0.005), (0.032, 0.11, 0.12), 0.012)
    mbox(p, "dark", sub(arm, -side * 0.045, 0.0, -0.05), (0.022, 0.12, 0.018), 0.004, 1)
    # Cotovelo: dobradiça com garfo, eixo e tampas; atuador por trás; o cabo passa por dentro
    # de um fole de borracha.
    hinge(p, axis_frame(elbow, "y"), 0.075, 0.048, fork_len=0.09)
    piston(p, pin.lerp(elbow, 0.3) + Vector((0, 0, 0.06)), elbow + Vector((0, -0.08, 0.07)), 0.016)
    boot(p, axis_frame(elbow + Vector((-side * 0.045, -0.01, 0.055)), "y"), 0.016, 0.06)
    cable(p, [pin.lerp(elbow, 0.4) + Vector((-side * 0.045, 0, -0.05)), elbow + Vector((-side * 0.045, 0.03, 0.055)),
              elbow + Vector((-side * 0.045, -0.05, 0.055))], 0.009)


def bit_forearm_left(p):
    e, wr = BIT["elbow_l"], BIT["wrist_l"]
    m = frame(e, wr - e, front=(0.3, 0, -1))
    length = (wr - e).length
    # Olhal do cotovelo e caixa de equipamento do antebraço, grande de propósito.
    mbox(p, "dark", sub(m, 0, 0.02, 0), (0.07, 0.07, 0.08), 0.012, 1)
    housing = sub(m, 0, length * 0.56, 0.01)
    mbox(p, "dark", housing, (0.2, length * 0.72, 0.21), 0.03)
    mbox(p, "shell", sub(housing, 0, 0.0, 0.035), (0.24, length * 0.66, 0.17), 0.04)
    mbox(p, "trim", sub(housing, 0, length * 0.3, 0.02), (0.25, 0.05, 0.25), 0.02)
    # Tampa de manutenção no lado de fora, ventilação na frente e luz de estado.
    hatch = sub(housing, -0.121, -0.02, 0.02, rot=(0, 0, 90))
    mbox(p, "dark", hatch, (0.1, 0.012, 0.1), 0.01, 1)
    for u in (-1, 1):
        for wv in (-1, 1):
            screw(p, sub(hatch, 0, 0.008, 0), u * 0.036, wv * 0.036, 0.007)
    vents(p, sub(housing, 0.02, -0.03, 0.123), 3, 0.1, depth=0.01, spacing=0.03)
    mbox(p, "glow", sub(housing, 0.06, 0.08, 0.124), (0.03, 0.03, 0.01), 0.004, 1)
    connector(p, sub(housing, 0.121, 0.05, 0.03, rot=(0, 0, -90)), 0.016)
    # Pulso: placa de fim, rolamento, pulso estreito, colar de borracha e placa da mão.
    wrist = sub(m, 0, length, 0)
    mtube(p, "dark", sub(wrist, 0, -0.005, 0), 0.07, 0.02, 16)
    mring(p, "metal", sub(wrist, 0, 0.012, 0), 0.052, 0.012, 16, 5)
    mtube(p, "dark", sub(wrist, 0, 0.04, 0), 0.036, 0.06, 12)
    mring(p, "rubber", sub(wrist, 0, 0.032, 0), 0.04, 0.012, 14, 5)
    plate = sub(wrist, 0, 0.074, 0)
    mbox(p, "dark", plate, (0.1, 0.02, 0.09), 0.008, 1)
    for u in (-1, 1):
        for wv in (-1, 1):
            mtube(p, "metal", sub(plate, u * 0.04, 0.012, wv * 0.034), 0.007, 0.008, 6)
    # Mão de três dedos, palma virada para o corpo.
    palm = sub(m, 0, length + 0.15, 0.0, rot=(0, -90, 180))
    hand(p, palm, fingers=3, scale=1.5, curl=1.2)
    cable(p, [at(m, 0.08, 0.02, -0.06), at(m, 0.12, length * 0.2, -0.09), at(m, 0.1, length * 0.4, -0.08)], 0.01)


def bit_forearm_right(p):
    e, muzzle = BIT["elbow_r"], BIT["muzzle"]
    m = frame(e, muzzle - e, front=(0, 1, 0))
    length = (muzzle - e).length
    mbox(p, "dark", sub(m, 0, 0.03, 0), (0.07, 0.08, 0.08), 0.012, 1)
    # Caixa do canhão: chassis, blindagem em três placas, anel de interface na frente.
    housing = sub(m, 0, 0.27, 0)
    mbox(p, "dark", housing, (0.22, 0.36, 0.22), 0.03)
    mbox(p, "shell", sub(housing, 0, -0.02, 0.045), (0.26, 0.28, 0.14), 0.04)
    for side in (-1, 1):
        mbox(p, "shell", sub(housing, side * 0.118, 0.02, -0.07), (0.035, 0.26, 0.07), 0.014)
    mbox(p, "trim", sub(housing, 0, 0.16, 0.0), (0.27, 0.05, 0.27), 0.02)
    mbox(p, "team", sub(housing, 0, -0.03, 0.118), (0.06, 0.2, 0.01), 0.004, 1)
    for i in range(3):
        mbox(p, "dark", sub(housing, 0.131, -0.03, 0.02 + (i - 1) * 0.03), (0.012, 0.12, 0.012), 0.004, 1)
    mbox(p, "glow", sub(housing, -0.07, -0.09, 0.117), (0.03, 0.03, 0.01), 0.004, 1)
    for v in (-1, 1):
        screw(p, sub(housing, 0.0, v * 0.1, 0.116, rot=(90, 0, 0)), 0.08, 0)
    ring = sub(m, 0, 0.47, 0)
    mtube(p, "metal", ring, 0.1, 0.03, 20, bevel=0.006)
    bolts(p, sub(ring, 0, 0.017, 0), 0.084, 6, size=0.01)
    cable(p, [at(m, -0.1, 0.05, 0.08), at(m, -0.14, 0.18, 0.1), at(m, -0.12, 0.3, 0.08)], 0.01)


def bit_gun(p):
    """Só o cano: é o que recua para dentro da caixa do antebraço quando dispara."""
    e, muzzle = BIT["elbow_r"], BIT["muzzle"]
    m = frame(e, muzzle - e, front=(0, 1, 0))
    length = (muzzle - e).length
    mtube(p, "dark", sub(m, 0, 0.5, 0), 0.07, 0.12, 16)
    mtube(p, "dark", sub(m, 0, 0.68, 0), 0.085, 0.3, 18, bevel=0.008)
    for v in (0.6, 0.66, 0.72):
        mring(p, "glow", sub(m, 0, v, 0), 0.088, 0.008, 18, 4)
    brake = sub(m, 0, length - 0.035, 0)
    mtube(p, "trim", brake, 0.1, 0.07, 18, bevel=0.012)
    for u in (-1, 1):
        mbox(p, "dark", sub(brake, u * 0.1, 0, 0), (0.025, 0.04, 0.05), 0.006, 1)
    mtube(p, "dark", sub(brake, 0, 0.036, 0), 0.062, 0.004, 16)
    mtube(p, "glow", sub(brake, 0, 0.03, 0), 0.05, 0.008, 16)


KNEE_Y = -0.275     # joelho, no espaço da perna (anca na origem)
ANKLE_Y = -0.535    # tornozelo: 0,105 m acima do chão


def bit_leg(p, out):
    """Perna do BIT como a de um humanoide a sério, no espaço da perna (pivô da anca na origem,
    chão em y = -hip.y); `out` é o lado de fora (+1 direita, -1 esquerda).
    - anca: prato de guinada (o motor está na bacia), eixo de rolamento ao longo de Z e o motor
      de arfagem grande ao longo de X, com a coxa pendurada no garfo;
    - coxa: viga com o atuador linear do joelho atrás e blindagem à frente e por fora;
    - joelho: cubo com tampas aparafusadas e a joelheira presa à coxa;
    - canela: dois atuadores do tornozelo atrás (o peso fica perto da anca, a canela é leve);
    - tornozelo: junta universal (arfagem ao longo de X, rolamento ao longo de Z) com sensor
      de força por baixo;
    - pé: placa rígida, sola com calcanhar e planta, dedo articulado; o tornozelo fica a 1/3
      do pé a contar do calcanhar.
    Tudo o que atravessa o joelho ou o tornozelo é redondo e centrado no eixo (cubos, tampas):
    o jogo corta a perna nesses planos e roda as partes. Os cabos passam pelo centro dos eixos
    (veio oco), por isso não partem quando a perna dobra."""
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = ANKLE_Y
    # A charneira do dedo (o tubo de metal por cima da sola): o dedo dobra aí ao descolar.
    mech_parts.LAST_TOE = (-BIT["hip"].y + 0.032, -0.17)
    ground = -BIT["hip"].y
    knee = Vector((0, KNEE_Y, 0))
    ankle = Vector((0, ANKLE_Y, 0))
    ox = "x" if out > 0 else "-x"
    # --- anca ---
    turn = Matrix.Translation((0, 0.04, 0))
    mtube(p, "metal", turn, 0.06, 0.014, 20)
    bolts(p, sub(turn, 0, 0.007, 0), 0.046, 6, size=0.008, proud=0.003)
    roll = axis_frame((0, 0.012, 0), "z")
    mtube(p, "dark", roll, 0.03, 0.15, 14, bevel=0.004)
    for dz in (-1, 1):
        mtube(p, "metal", axis_frame((0, 0.012, dz * 0.08), "z"), 0.022, 0.012, 12)
    for k in (-1, 1):
        mbox(p, "dark", Matrix.Translation((k * 0.064, -0.005, 0.0)), (0.02, 0.075, 0.12), 0.01)
    motor = axis_frame((0, 0, 0), ox)
    mtube(p, "dark", motor, 0.074, 0.106, 22, bevel=0.008)
    cap = sub(motor, 0, 0.06, 0)
    mtube(p, "metal", cap, 0.06, 0.014, 20)
    bolts(p, sub(cap, 0, 0.008, 0), 0.046, 6, size=0.009)
    mtube(p, "metal", sub(cap, 0, 0.012, 0), 0.02, 0.016, 8)
    mtube(p, "metal", sub(motor, 0, -0.058, 0), 0.04, 0.012, 16)
    vents(p, sub(Matrix.Translation((0, -0.002, 0.074)), rot=(90, 0, 0)), 3, 0.06, depth=0.006, spacing=0.022, height=0.008)
    # --- coxa ---
    beam_top, beam_bot = -0.05, KNEE_Y + 0.05
    mbox(p, "dark", sub(Matrix.Translation((0, (beam_top + beam_bot) / 2, 0.0)), rot=(0, 0, 180)),
         (0.124, beam_top - beam_bot, 0.12), 0.018, taper=(0.86, 0.9))
    front = sub(Matrix.Translation((0, -0.148, -0.078)), rot=(-5, 0, 0))
    mbox(p, "shell", front, (0.18, 0.18, 0.05), 0.024)
    mbox(p, "dark", sub(front, 0, 0.0, -0.026), (0.07, 0.1, 0.006), 0.003, 1)
    for u in (-1, 1):
        for v in (-1, 1):
            screw(p, sub(front, u * 0.064, v * 0.066, -0.026, rot=(-90, 0, 0)), 0, 0, 0.007)
    side_plate = Matrix.Translation((out * 0.073, -0.15, 0.005))
    mbox(p, "trim", side_plate, (0.024, 0.16, 0.13), 0.011)
    vents(p, sub(side_plate, out * 0.013, 0.0, 0.0, rot=(0, 0, 0)), 3, 0.012, depth=0.085, spacing=0.027)
    # Atuador do joelho atrás da coxa: corpo no alto (perto da anca), haste até à junta.
    piston(p, (0, -0.045, 0.084), (0, KNEE_Y + 0.016, 0.07), 0.025)
    mbox(p, "dark", Matrix.Translation((0, -0.05, 0.07)), (0.07, 0.03, 0.035), 0.006, 1)
    # Joelheira, presa à ponta da coxa por cima da junta (não bate na canela ao dobrar).
    pad = sub(Matrix.Translation((0, KNEE_Y + 0.047, -0.086)), rot=(14, 0, 0))
    mbox(p, "trim", pad, (0.16, 0.075, 0.045), 0.018)
    for u in (-1, 1):
        screw(p, sub(pad, u * 0.045, 0.0, -0.021, rot=(-90, 0, 0)), 0, 0, 0.006)
    # --- joelho: garfo da coxa (faces redondas no eixo), cubo, tampas aparafusadas ---
    for k in (-1, 1):
        cx = k * 0.072
        mbox(p, "dark", Matrix.Translation((cx, KNEE_Y + 0.045, 0.0)), (0.024, 0.09, 0.1), 0.008)
        mtube(p, "dark", axis_frame((cx, KNEE_Y, 0), "x"), 0.05, 0.024, 18)
    hub = axis_frame(knee, ox)
    mtube(p, "dark", hub, 0.056, 0.12, 20, bevel=0.006)
    kcap = sub(hub, 0, 0.092, 0)
    mtube(p, "metal", kcap, 0.04, 0.012, 18)
    bolts(p, sub(kcap, 0, 0.006, 0), 0.03, 5, size=0.007, proud=0.003)
    mtube(p, "metal", sub(hub, 0, -0.092, 0), 0.036, 0.012, 16)
    # --- canela ---
    shin_top, shin_bot = KNEE_Y - 0.045, ANKLE_Y + 0.045
    mbox(p, "dark", Matrix.Translation((0, (shin_top + shin_bot) / 2, 0.012)), (0.1, shin_top - shin_bot, 0.09), 0.015)
    mbox(p, "dark", Matrix.Translation((0, KNEE_Y - 0.03, 0.0)), (0.11, 0.03, 0.1), 0.01, 1)
    guard = Matrix.Translation((0, (shin_top + shin_bot) / 2 + 0.005, -0.067))
    mbox(p, "shell", sub(guard, rot=(0, 0, 180)), (0.15, 0.2, 0.046), 0.02, taper=(0.8, 0.9))
    for u in (-1, 1):
        for v in (-1, 1):
            screw(p, sub(guard, u * 0.04, v * 0.06, -0.021, rot=(-90, 0, 0)), 0, 0, 0.006)
    outer = Matrix.Translation((out * 0.058, (shin_top + shin_bot) / 2, 0.02))
    mbox(p, "trim", outer, (0.02, 0.14, 0.09), 0.008)
    warning(p, plane((out * 0.0685, (shin_top + shin_bot) / 2 - 0.035, 0.02), (out, 0, 0), (0, 0, -out)), 0.03, 0.003)
    # Os dois atuadores do tornozelo (arfagem e rolamento juntos), atrás, a puxar bielas.
    for u in (-1, 1):
        piston(p, (u * 0.036, shin_top - 0.005, 0.078), (u * 0.036, ANKLE_Y + 0.022, 0.064), 0.019)
    calf = Matrix.Translation((0, shin_top - 0.045, 0.108))
    mbox(p, "shell", calf, (0.13, 0.085, 0.028), 0.012)
    for u in (-1, 1):
        screw(p, sub(calf, u * 0.042, 0.0, 0.014, rot=(90, 0, 0)), 0, 0, 0.006)
    mring(p, "rubber", Matrix.Translation((0, ANKLE_Y + 0.05, 0.01)), 0.052, 0.012, 16, 5)
    # --- tornozelo: garfo da canela (faces redondas no eixo), cruzeta de dois eixos ---
    for k in (-1, 1):
        cx = k * 0.052
        mbox(p, "dark", Matrix.Translation((cx, ANKLE_Y + 0.03, 0.0)), (0.018, 0.06, 0.07), 0.006)
        mtube(p, "dark", axis_frame((cx, ANKLE_Y, 0), "x"), 0.035, 0.018, 16)
    ahub = axis_frame(ankle, ox)
    mtube(p, "metal", ahub, 0.028, 0.086, 16)
    acap = sub(ahub, 0, 0.066, 0)
    mtube(p, "metal", acap, 0.026, 0.01, 14)
    bolts(p, sub(acap, 0, 0.005, 0), 0.017, 4, size=0.005, proud=0.002)
    # Por baixo do eixo de arfagem: o bloco do rolamento (pino ao longo de Z) e o sensor de força.
    roll_y = ANKLE_Y - 0.036
    mbox(p, "dark", Matrix.Translation((0, roll_y, 0.0)), (0.06, 0.03, 0.1), 0.008, 1)
    mtube(p, "metal", axis_frame((0, roll_y, 0.0), "z"), 0.011, 0.13, 8)
    sensor = Matrix.Translation((0, ground + 0.058, 0.0))
    mtube(p, "metal", sensor, 0.046, 0.018, 18)
    mtube(p, "dark", sub(sensor, 0, 0.012, 0), 0.034, 0.01, 16)
    bolts(p, sub(sensor, 0, 0.01, 0), 0.04, 4, size=0.006, proud=0.002, phase=0.785)
    # --- pé: o tornozelo a 1/3 do pé a contar do calcanhar ---
    heel_z, toe_z = 0.13, -0.27
    length = heel_z - toe_z
    width = 0.235
    mid_z = (heel_z + toe_z) / 2
    # Sola: calcanhar e planta (com o arco entre eles), placa de metal por cima.
    mbox(p, "rubber", Matrix.Translation((0, ground + 0.013, heel_z - 0.055)), (width * 0.92, 0.026, 0.11), 0.01, 2)
    mbox(p, "rubber", Matrix.Translation((0, ground + 0.013, -0.12)), (width, 0.026, 0.15), 0.01, 2)
    mbox(p, "metal", Matrix.Translation((0, ground + 0.034, mid_z + 0.03)), (width * 0.94, 0.016, length * 0.82), 0.006, 1)
    top = Matrix.Translation((0, ground + 0.058, -0.04))
    mbox(p, "shell", top, (width * 0.84, 0.034, 0.2), 0.016)
    for u in (-1, 1):
        for v in (-1, 1):
            screw(p, sub(top, u * 0.06, 0.018, v * 0.07), 0, 0, 0.006)
    mbox(p, "trim", Matrix.Translation((0, ground + 0.045, heel_z - 0.022)), (width * 0.76, 0.05, 0.045), 0.016)
    # Dedo articulado: dobradiça ao longo de X e a placa do dedo.
    hinge_z = toe_z + 0.1
    mtube(p, "metal", axis_frame((0, ground + 0.032, hinge_z), "x"), 0.012, width * 0.9, 8)
    mbox(p, "shell", sub(Matrix.Translation((0, ground + 0.03, toe_z + 0.05)), rot=(4, 0, 0)), (width * 0.9, 0.034, 0.095), 0.014)
    mbox(p, "rubber", Matrix.Translation((0, ground + 0.011, toe_z + 0.05)), (width * 0.88, 0.022, 0.09), 0.008, 1)
    # Cabos: da anca ao joelho e do joelho ao tornozelo, pelo centro dos eixos (veio oco), com
    # braçadeiras na coxa e na canela; do tornozelo vai um ao sensor do pé.
    kx, ax = out * 0.096, out * 0.075
    cable(p, [(out * 0.114, 0.0, 0.0), (out * 0.098, -0.07, 0.05), (out * 0.09, -0.16, 0.055), (kx, KNEE_Y + 0.05, 0.03), (kx, KNEE_Y, 0.0)], 0.009)
    cable(p, [(kx, KNEE_Y, 0.0), (out * 0.08, KNEE_Y - 0.06, 0.04), (out * 0.072, ANKLE_Y + 0.08, 0.04), (ax, ANKLE_Y + 0.03, 0.02), (ax, ANKLE_Y, 0.0)], 0.008)
    cable(p, [(ax, ANKLE_Y, 0.0), (out * 0.07, roll_y - 0.01, 0.02), (out * 0.05, ground + 0.066, 0.03)], 0.007)
    for y, z in ((-0.11, 0.054), (KNEE_Y - 0.11, 0.036)):
        mring(p, "metal", sub(Matrix.Translation((out * 0.088, y, z)), rot=(0, 0, 0)), 0.014, 0.004, 10, 4)


BH_TOP = 1.76  # topo do BIT sem pescoço


def bit_hull(p):
    """BIT sem pescoço: o tronco sobe numa só caixa alta, um monitor com pernas. O ecrã-cara
    fica no alto da frente, sob a pala; ilhargas altas correm do peito ao tampo, e o telémetro,
    o lidar e a antena passam para o casco."""
    bit_torso(p, with_neck=False)
    w, d = 0.64, 0.46
    face_y = 1.54
    HEADS["bit3_hull"] = {"top": round(BH_TOP + 0.03, 3), "center": face_y, "aspect": round(SCREEN[0] / SCREEN[1], 3)}
    mbox(p, "dark", Matrix.Translation((0, 1.52, 0.02)), (w - 0.07, 0.42, d - 0.06), 0.05, 2)
    for side in (-1, 1):
        mbox(p, "shell", Matrix.Translation((side * (w / 2 - 0.02), 1.34, 0.03)), (0.05, 0.84, d - 0.12), 0.025)
    mbox(p, "shell", Matrix.Translation((0, BH_TOP - 0.02, 0.03)), (w - 0.02, 0.05, d - 0.08), 0.03)
    mbox(p, "shell", Matrix.Translation((0, 1.55, 0.24)), (w - 0.1, 0.36, 0.045), 0.025)
    front = -0.2
    base = Matrix.Translation((0, face_y, 0.0))
    mbox(p, "trim", sub(Matrix.Translation((0, BH_TOP - 0.05, front)), rot=(-8, 0, 0)), (w + 0.02, 0.075, 0.1), 0.03)
    for side in (-1, 1):
        mbox(p, "shell", Matrix.Translation((side * (SCREEN[0] / 2 + 0.05), face_y - 0.01, front + 0.01)), (0.07, 0.26, 0.08), 0.022)
    mbox(p, "shell", Matrix.Translation((0, face_y - 0.135, front + 0.01)), (w - 0.06, 0.05, 0.08), 0.022)
    mbox(p, "dark", Matrix.Translation((0, face_y, front + 0.045)), (SCREEN[0] + 0.04, SCREEN[1] + 0.04, 0.05), 0.012, 1)
    ring_m = Matrix.Translation((0, face_y, front + 0.005))
    for dy in (-1, 1):
        mbox(p, "metal", sub(ring_m, 0, dy * (SCREEN[1] / 2 + 0.008), 0), (SCREEN[0] + 0.03, 0.012, 0.012), 0.004, 1)
    for dx in (-1, 1):
        mbox(p, "metal", sub(ring_m, dx * (SCREEN[0] / 2 + 0.008), 0, 0), (0.012, SCREEN[1] + 0.03, 0.012), 0.004, 1)
    p.screen((0, face_y, front + 0.015), SCREEN, bulge=0.012)
    mbox(p, "team", Matrix.Translation((0, BH_TOP + 0.007, 0.0)), (0.09, 0.012, d - 0.2), 0.004, 1)
    top_m = Matrix.Translation((0, BH_TOP + 0.006, 0.03))
    for u in (-1, 1):
        for wv in (-1, 1):
            screw(p, top_m, u * (w / 2 - 0.06), wv * ((d - 0.1) / 2 - 0.04))
    mount = Matrix.Translation((w / 2 + 0.03, face_y + 0.03, -0.06))
    mbox(p, "dark", mount, (0.05, 0.11, 0.13), 0.014)
    lens = sub(Matrix.Translation((w / 2 + 0.06, face_y + 0.04, -0.13)), rot=(-90, 0, 0))
    mtube(p, "trim", lens, 0.042, 0.1, 16, bevel=0.006)
    mtube(p, "metal", sub(lens, 0, 0.053, 0), 0.034, 0.012, 16)
    mtube(p, "screen", sub(lens, 0, 0.057, 0), 0.03, 0.006, 16)
    mtube(p, "glow", sub(lens, 0, 0.061, 0), 0.011, 0.004, 12)
    lid = Matrix.Translation((-0.15, BH_TOP + 0.025, 0.07))
    mtube(p, "dark", lid, 0.07, 0.045, 18, bevel=0.008)
    mring(p, "glow", lid, 0.071, 0.006, 22, 4)
    mtube(p, "metal", sub(lid, 0, 0.03, 0), 0.052, 0.018, 16, bevel=0.004)
    ant = Vector((0.19, BH_TOP, 0.15))
    mtube(p, "metal", Matrix.Translation(ant + Vector((0, 0.012, 0))), 0.028, 0.03, 10, bevel=0.005)
    rod(p, "dark", ant + Vector((0, 0.02, 0)), ant + Vector((0.02, 0.24, 0.02)), 0.008, 6)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=5, radius=0.024)
    p.add("glow", bm, Matrix.Translation(ant + Vector((0.02, 0.255, 0.02))))
    serial(p, plane((0.13, 1.5, 0.2635), (0, 0, 1), (1, 0, 0)), "01", 0.04)
    mbox(p, "glow", sub(Matrix.Translation((-w / 2 - 0.004, face_y + 0.06, -0.1)), rot=(0, 0, 90)), (0.03, 0.012, 0.018), 0.004, 1)

def define_parts():
    import mech_cast
    mech_cast.define(part)
    import arena_parts
    arena_parts.define(part)
    import env_parts
    env_parts.define(part)
    # The refined nature replaces env_parts' faceted trees, rocks, mountains and clouds.
    import nature_parts
    nature_parts.define(part)
    part("bit2_head")(bit_head)
    part("bit2_torso")(bit_torso)
    part("bit3_hull")(bit_hull)

    @part("bit2_shoulders")
    def _(p):
        for side in (-1, 1):
            bit_shoulder(p, side)

    @part("bit2_arm")
    def _(p):
        bit_upper_arm(p, -1, BIT["elbow_l"])
        bit_upper_arm(p, 1, BIT["elbow_r"])
        bit_forearm_left(p)
        bit_forearm_right(p)

    part("bit2_gun")(bit_gun)

    @part("bit2_leg_l")
    def _(p):
        bit_leg(p, -1)

    @part("bit2_leg_r")
    def _(p):
        bit_leg(p, 1)

    # BIT v3: mãos de cinco dedos e o antebraço direito que se transforma no canhão
    # (substitui "bit2_arm" e "bit2_gun"; os pivôs vão para art/robots/rigs.json).
    import bit_arms
    bit_arms.define(part)
    # GANCHO v3: o corsário refeito como um navio que anda (pernas, tronco, braços que se
    # transformam no canhão de bordo e na âncora); substitui as peças do v2 com os mesmos nomes.
    import gancho_pirate
    gancho_pirate.define(part)
    # SALVO v3: o veterano da grande guerra robótica (ancas, pernas e pés novos, o braço direito que
    # se transforma no cano duplo, o casulo que abre e os acessórios); substitui as peças do v2.
    import salvo_veteran
    salvo_veteran.define(part)
    # HÉLIO v4: o cavaleiro do sol, alto (elmo, couraça em V, asas, disco de sol, escudo e a mão
    # direita que se transforma na Espada Solar) e o HÉLIO POENTE (o sol poente, a couraça
    # rachada, a auréola partida e a lança); peças helio7_* e helio7x_* e os rigs helio7/helio7x.
    import helio_knight
    helio_knight.define(part)
    # ECLIPSE v4: o cavaleiro negro (o peito de sempre; o elmo com a coroa do eclipse e as lâminas
    # das faces, a capa, o tabardo, as correntes, as esporas e a mão que se transforma na espada
    # grande) e o ECLIPSE RUBRO (coroa de espigões, sol negro, veias e a Foice do Eclipse); peças
    # eclipse7_* e eclipse7x_* e os rigs eclipse7/eclipse7x.
    import eclipse_knight
    eclipse_knight.define(part)
