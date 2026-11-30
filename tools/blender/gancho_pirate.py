"""GANCHO v3: o corsário das rotas refeito como um navio que anda.

Importado por mech_kit.define_parts (que lhe passa `part`), depois do mech_cast: as peças daqui
substituem as do GANCHO v2 com os mesmos nomes (o roster não muda). Coordenadas do Godot, no
espaço do corpo: Y para cima, frente em -Z, direita em +X.

Nada é igual ao BIT: aqui não há pistões, servos nem foles. A mecânica é a de um veleiro:
- as juntas são munhões de canhão (o pino assenta num berço e é preso por uma capa de ferro
  com chaveta), eixos de carreta com cavilhas e dobradiças de leme (macho e fêmea);
- os músculos são talhas (dois moitões e a corda que corre entre eles) e cordas-tendões que
  passam em roldanas; os molinetes têm roquete e lingueta;
- a cintura é um cabrestante (o tambor que roda com as barras e trava nos linguetes);
- as peças são de casaca de capitão: mangas com canhão e botões de latão, dragonas com
  franjas, botas de abordagem de cano alto com fivelas e biqueira quadrada.

Os braços transformam-se (robots.gd lê art/robots/rigs.json, chave "gancho2"):
- o direito é uma bateria de bordo: a guarda de sabre fecha-se sobre a mão, a mão recolhe
  para dentro da manga puxada pela corrente do molinete, a portinhola abre e o canhão sai
  no reparo de rodas; a serpentina desce o morrão aceso ao ouvido do canhão (pista "deploy");
- o esquerdo é a mão-gancho que se faz âncora de almirantado: a haste sai pelo escovém, a
  segunda pata abre, a primeira desdobra-se do gancho, o cepo roda e tranca (pista "anchor").
"""
import math

import bmesh
from mathutils import Matrix, Vector

import mech_kit as mk
from mech_kit import (at, axis_frame, bolts, cyl_panel, frame, lathe, mbox, mring, mtube, plane, rod,
                      screw, sphere_panel, sub, vents, warning)
from mech_cast import GANCHO, arc_tube, ball, extruded, rev_panel
from mech_parts import T

# Pivôs, eixos e tempos das peças que se mexem (robot_kit escreve art/robots/rigs.json).
RIG = {}

# As ancas mais juntas do que no v2 (0,19 em vez de 0,21), à mesma altura: a bacia não fica mais
# larga do que a pipa.
HIP = Vector((0.19, GANCHO["hip"].y, 0.0))
KNEE_Y = -0.25                 # joelho, no espaço da perna (anca na origem)
ANKLE_Y = -0.53                # tornozelo: 0,11 m acima do chão
TOE_Y = -HIP.y + 0.018         # a charneira dos dedos, rente à sola…
TOE_Z = -0.16                  # …na planta do pé


# ======================================================================================
# Zonas da perna: a geometria vai inteira para a coxa, a canela ou o pé (robot_kit.Part.zone)
# ======================================================================================
class zone:
    def __init__(self, p, name):
        self.p, self.name = p, name

    def __enter__(self):
        self.prev = getattr(self.p, "zone", None)
        self.p.zone = self.name

    def __exit__(self, *exc):
        self.p.zone = self.prev


# ======================================================================================
# Ferragens de bordo
# ======================================================================================
def _catmull(points, per=6):
    """Pontos de uma curva suave que passa por `points` (Catmull-Rom)."""
    pts = [Vector(q) for q in points]
    if len(pts) < 3:
        a, b = pts
        return [a.lerp(b, i / per) for i in range(per + 1)]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        for k in range(per):
            t = k / per
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(pts[-1])
    return out


def rope(p, points, radius=0.009, role="trim", sides=9, lay=0.035, per=None, ends=True, twist=0.17):
    """Corda de cânhamo torcida: um tubo de três cordões cujo perfil roda ao longo do caminho
    (passo `lay`), suave entre os pontos; nas pontas, falcaças (voltas de fio) a rematar."""
    pts = [Vector(q) for q in points]
    length = sum((b - a).length for a, b in zip(pts, pts[1:]))
    per = per or max(3, int(length / max(radius * 2.2, 0.012) / max(len(pts) - 1, 1)))
    path = _catmull(pts, per)
    sides = mk.lod(sides, 6)
    bm = bmesh.new()
    rings = []
    s = 0.0
    prev_n = None
    for i, q in enumerate(path):
        if i > 0:
            s += (q - path[i - 1]).length
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if prev_n is None:
            ref = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
            n = (ref - t * ref.dot(t)).normalized()
        else:
            n = (prev_n - t * prev_n.dot(t)).normalized()
        prev_n = n
        b = t.cross(n)
        phase = s / lay * math.tau
        ring = []
        for k in range(sides):
            a = k / sides * math.tau
            r = radius * (1.0 + twist * math.cos(3 * a - phase))
            ring.append(bm.verts.new(q + (n * math.cos(a) + b * math.sin(a)) * r))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((r0[k], r0[j], r1[j], r1[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, Matrix.Identity(4))
    if ends and twist > 0:
        for i0, i1 in ((0, 1), (-1, -2)):
            d = (path[i1] - path[i0]).normalized()
            mring(p, "dark", frame(path[i0] + d * radius * 1.2, d), radius * 1.02, radius * 0.32, 10, 4)


def bar(p, points, radius, role="metal", per=6):
    """Varão forjado e curvo (guardas de sabre, ganchos): um tubo redondo e suave pelos pontos."""
    rope(p, points, radius, role, sides=10, per=per, ends=False, twist=0.0)


def seizing(p, at_point, direction, radius, role="dark"):
    """Falcaça: voltas de fio apertadas à volta de uma corda ou de uma haste."""
    d = Vector(direction).normalized()
    for k in (-1, 0, 1):
        mring(p, role, frame(Vector(at_point) + d * k * radius * 0.7, d), radius * 1.05, radius * 0.3, 10, 4)


def rivet(p, pos, normal, r=0.0065, role="metal"):
    """Rebite de cabeça redonda (latão) a sair da superfície."""
    n = Vector(normal).normalized()
    mk.dome(p, role, frame(Vector(pos) - n * 0.001, n), r, r * 0.7, 8, 3)


def block(p, m, length=0.062, width=0.042, thick=0.03, sheaves=1, role="dark"):
    """Moitão: caixa oval de madeira com a roda de latão à vista na fenda, o perno a
    atravessar, a alça de corda à volta e o olhal em cima. `m`: Y local ao longo do moitão
    (o olhal para +Y), X local ao longo do perno."""
    mk.capsule(p, role, sub(m, 0, 0, 0), width / 2, length, 12)
    for k in range(sheaves):
        u = (k - (sheaves - 1) / 2) * thick * 0.5
        mtube(p, "metal", sub(m, u, 0, 0, rot=(0, 0, 90)), width * 0.36, thick * 0.32, 14)
    mtube(p, "metal", sub(m, 0, 0, 0, rot=(0, 0, 90)), width * 0.1, thick * 1.25, 8)
    for s in (-1, 1):
        mk.dome(p, "metal", sub(m, s * thick * 0.62, 0, 0, rot=(0, 0, -90 * s)), width * 0.13, width * 0.06, 8, 2)
    # A alça de corda à volta da caixa (o estropo) e o olhal de ferro em cima.
    mring(p, "trim", sub(m, 0, length * 0.12, 0), width * 0.52, 0.0055, 16, 5)
    mring(p, "metal", sub(m, 0, length / 2 + 0.012, 0, rot=(0, 0, 90)), 0.011, 0.0035, 10, 4)


def buckle(p, m, w=0.05, h=0.04, bar=0.006, role="metal"):
    """Fivela de latão: moldura quadrada, travessa e fuzilhão (Y local = normal, X = ao longo da
    correia)."""
    for v in (-1, 1):
        mbox(p, role, sub(m, 0, bar / 2, v * h / 2), (w, bar, bar), 0.002, 1)
    for u in (-1, 1):
        mbox(p, role, sub(m, u * w / 2, bar / 2, 0), (bar, bar, h + bar), 0.002, 1)
    mbox(p, role, sub(m, -w * 0.12, bar / 2, 0), (bar * 0.8, bar, h), 0.002, 1)
    mbox(p, "metal", sub(m, w * 0.12, bar * 0.9, 0), (w * 0.48, bar * 0.6, bar * 0.6), 0.001, 1)


def loft(p, role, m, sections, n=2.6, steps=12):
    """Sólido varrido ao longo do Z local de `m` (a gáspea de uma bota, uma manga achatada):
    cada secção (z, meia largura, altura, y da base) é um arco superelíptico por cima de uma base
    plana; as pontas fecham com a própria secção (biqueira quadrada)."""
    steps = mk.lod(steps, 6)
    bm = bmesh.new()
    rings = []
    for z, w, h, y0 in sections:
        ring = []
        for i in range(steps + 1):
            a = i / steps * math.pi
            c, s = math.cos(a), math.sin(a)
            x = w * math.copysign(abs(c) ** (2 / n), c)
            y = y0 + h * abs(s) ** (2 / n)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(len(r0)):
            j = (i + 1) % len(r0)
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, m)


def strap_ring(p, center, radius, lon, width=0.022, role="rubber", thick=0.008):
    """Correia de couro à volta de uma perna/braço (eixo Y), só no arco `lon`."""
    cyl_panel(p, role, T(*center), radius + thick, width, lon, thick, (max(8, int(abs(lon[1] - lon[0]) / 14)), 1))


def ratchet(p, m, radius, teeth=10, width=0.012, role="metal"):
    """Roquete: roda de dentes de serra à volta do Y local de `m`, com a lingueta presa num
    perno ao lado (travava o molinete para não desandar)."""
    mtube(p, role, m, radius * 0.8, width, 16)
    for i in range(teeth):
        a = i / teeth * math.tau
        c = sub(m, math.cos(a) * radius * 0.86, 0, math.sin(a) * radius * 0.86, rot=(0, -math.degrees(a) - 28, 0))
        mbox(p, role, c, (radius * 0.3, width * 0.96, radius * 0.22), 0.0, 1)
    pawl_pin = sub(m, radius * 1.25, 0, radius * 0.55)
    mtube(p, "metal", pawl_pin, radius * 0.14, width * 1.6, 8)
    mbox(p, "dark", sub(pawl_pin, -radius * 0.3, 0, -radius * 0.2, rot=(0, 35, 0)), (radius * 0.75, width * 0.8, radius * 0.18), 0.002, 1)


def chain_links(p, a, b, link=0.032, wire=0.0055, role="metal", phase=0):
    """Corrente de elos ovais de `a` a `b`, cada elo virado 90° em relação ao vizinho."""
    a, b = Vector(a), Vector(b)
    d = b - a
    n = max(1, int(d.length / (link * 0.78)))
    u = d.normalized()
    ref = Vector((0, 1, 0)) if abs(u.y) < 0.9 else Vector((1, 0, 0))
    n1 = (ref - u * ref.dot(u)).normalized()
    n2 = u.cross(n1)
    for i in range(n):
        c = a + d * ((i + 0.5) / n)
        nrm = n1 if (i + phase) % 2 == 0 else n2
        m = frame(c, nrm, front=u)
        scale = Matrix.Diagonal((1.0, 1.0, 1.55, 1.0))
        mring(p, role, m @ scale, link * 0.3, wire, 12, 4)


def trunnion_cap(p, center, axis_sign, radius=0.03, role="dark"):
    """Capa de munhão: cinta de ferro em arco por cima do pino (eixo X), com o olhal à frente e
    a chaveta (cunha) a travá-la."""
    face = axis_frame(center, "x")
    arc_tube(p, role, face, radius, 0.0075, -100, 100, 14, 6)
    tip = Vector(center) + Vector((0, -0.002, -radius - 0.004))
    mtube(p, "metal", frame(tip, (1, 0, 0)), 0.0085, 0.02, 8)
    mbox(p, "metal", T(tip.x + axis_sign * 0.014, tip.y - 0.012, tip.z), (0.006, 0.026, 0.008), 0.001, 1)


# ======================================================================================
# Pernas: botas de abordagem
# ======================================================================================
def ellipsoid(p, role, m, rx, ry, rz, detail=14):
    """Elipsoide com os semieixos (rx, ry, rz) ao longo dos eixos de `m`."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=mk.lod(detail, 8), v_segments=max(4, mk.lod(detail, 8) // 2), radius=1.0)
    p.add(role, bm, m @ Matrix.Diagonal((rx, ry, rz, 1.0)))


def skull_emblem(p, m, s=1.0, bone="label", sockets="glow"):
    """Caveira e ossos cruzados em relevo num referencial de marcação (`plane`: X à direita, Y para
    fora, Z para cima); `s` é a escala (1 = caveira de 6,5 cm de largo)."""
    ms = m @ Matrix.Scale(s, 4)
    # Os dois ossos cruzados por trás, com os nós nas pontas.
    for k in (-1, 1):
        a, b = Vector((-0.056 * k, 0.0, -0.05)), Vector((0.056 * k, 0.0, 0.026))
        rod(p, bone, at(ms, *a), at(ms, *b), 0.0058 * s, 6)
        d = (b - a).normalized()
        n = Vector((-d.z, 0.0, d.x))
        for end in (a, b):
            for u in (-1, 1):
                ball(p, bone, at(ms, *(end + n * 0.0075 * u)), 0.0085 * s, 6)
    # A caveira: o crânio, as maçãs e o queixo, os dentes, as órbitas (acesas) e o nariz.
    ellipsoid(p, bone, ms @ T(0.0, 0.007, 0.01), 0.032, 0.014, 0.03, 12)
    mbox(p, bone, ms @ T(0.0, 0.008, -0.02), (0.036, 0.014, 0.022), 0.006, 2)
    for x in (-0.009, 0.0, 0.009):
        mbox(p, "dark", ms @ T(x, 0.015, -0.025), (0.0025, 0.003, 0.012), 0.0, 1)
    for x in (-0.0125, 0.0125):
        ellipsoid(p, sockets, ms @ T(x, 0.0175, 0.012), 0.0095, 0.0045, 0.0105, 8)
    mbox(p, "dark", sub(ms, 0.0, 0.0205, -0.004, rot=(0, 45, 0)), (0.0065, 0.003, 0.0065), 0.0, 1)


def _mir(out, lo):
    """Arco de longitudes (graus, 0 = +X) da perna direita espelhado para a esquerda."""
    return lo if out > 0 else (180 - lo[1], 180 - lo[0])


def leg_thigh(p, out):
    """A anca e a coxa do GANCHO (iguais na bota e na perna de pau do GANCHO NEGRO), na zona
    "_thigh": a forquilha, a culatra, os calções, a liga, a talha, o molinete e o garfo do joelho."""
    ox = "x" if out > 0 else "-x"
    # --- anca: forquilha (haste, colar, travessa e garfo) ---
    mtube(p, "metal", T(0, 0.075, 0), 0.025, 0.07, 14)
    mring(p, "metal", T(0, 0.044, 0), 0.034, 0.009, 16, 5)
    mbox(p, "dark", T(0, 0.03, 0), (0.175, 0.026, 0.09), 0.01)
    for k in (-1, 1):
        cx = k * 0.075
        mbox(p, "dark", T(cx, 0.012, 0), (0.022, 0.045, 0.09), 0.008)
        mtube(p, "dark", axis_frame((cx, 0, 0), "x"), 0.046, 0.022, 18)
        trunnion_cap(p, (cx + k * 0.016, 0, 0), k, 0.031)
    # Os munhões (o pino de arfagem) e a culatra da coxa entre as faces do garfo: o tambor
    # com dois aros de latão e o botão de culatra atrás, como num canhão.
    mtube(p, "metal", axis_frame((0, 0, 0), "x"), 0.022, 0.2, 12)
    for k in (-1, 1):
        mk.dome(p, "metal", axis_frame((k * 0.101, 0, 0), "x" if k > 0 else "-x"), 0.022, 0.012, 12, 3)
    mtube(p, "dark", axis_frame((0, 0, 0), "x"), 0.05, 0.126, 20, bevel=0.006)
    for k in (-1, 1):
        mring(p, "metal", axis_frame((k * 0.046, 0, 0), "x"), 0.051, 0.0065, 20, 5)
    mtube(p, "dark", frame((0, -0.004, 0.06), (0, 0, 1)), 0.016, 0.026, 10)
    ball(p, "metal", (0, -0.004, 0.079), 0.017, 10)
    # --- coxa: a verga escura e os calções de lona por cima ---
    top, bottom = -0.05, KNEE_Y + 0.068
    mbox(p, "dark", T(0, (top + bottom) / 2, 0.0), (0.104, top - bottom, 0.096), 0.016, taper=(1.08, 1.06))
    prof = [(KNEE_Y + 0.06, 0.088), (-0.16, 0.098), (-0.1, 0.1), (-0.052, 0.09)]
    for lo in ((-140, -40), _mir(out, (-32, 32)), _mir(out, (40, 80)), _mir(out, (148, 212))):
        rev_panel(p, "trim", T(0, 0, 0), prof, (KNEE_Y + 0.06, -0.052), lo, 0.022, (8, 6), gap=0.008)
    # Rebites de latão nas costuras do pano de fora.
    from mech_cast import profile_radius
    outer = _mir(out, (-32, 32))
    for lon in (outer[0] + 5, outer[1] - 5):
        a = math.radians(lon)
        for y in (-0.08, -0.13, -0.175):
            r = profile_radius(prof, y) + 0.001
            rivet(p, (r * math.cos(a), y, r * math.sin(a)), (math.cos(a), 0, math.sin(a)), 0.006)
    # A liga por baixo dos calções e o laço na cor da equipa, por fora.
    mring(p, "rubber", T(0, KNEE_Y + 0.062, 0), 0.09, 0.009, 22, 5)
    bow = Vector((out * 0.094, KNEE_Y + 0.064, -0.02))
    for s in (-1, 1):
        mring(p, "team", frame(bow + Vector((0, 0.0, s * 0.022)), (1, 0, 0), front=(0, 0, s)) @ Matrix.Diagonal((1.0, 1.0, 1.6, 1.0)), 0.014, 0.0045, 10, 4)
        mbox(p, "team", sub(T(*(bow + Vector((out * 0.004, -0.03, s * 0.012)))), rot=(s * 12, 0, 0)), (0.006, 0.05, 0.012), 0.002, 1)
    ball(p, "team", bow + Vector((out * 0.004, 0, 0)), 0.009, 8)
    # A talha do joelho atrás da coxa: olhal na travessa, dois moitões e a corda a correr
    # entre eles; o chicote vai para o molinete de fora.
    mring(p, "metal", frame((0, 0.03, 0.052), (1, 0, 0)), 0.011, 0.004, 10, 4)
    up = Vector((0, -0.03, 0.082))
    lo_b = Vector((0, -0.158, 0.082))
    block(p, frame(up, (0, 1, 0), front=(0, 0, -1)), 0.06, 0.04, 0.03)
    block(p, frame(lo_b, (0, -1, 0), front=(0, 0, -1)), 0.06, 0.04, 0.03)
    for u in (-0.011, 0.0, 0.011):
        rope(p, [up + Vector((u, -0.02, 0.0)), lo_b + Vector((u, 0.02, 0.0))], 0.0045, per=6, ends=False)
    mbox(p, "dark", T(0, KNEE_Y + 0.072, 0.058), (0.06, 0.03, 0.03), 0.006, 1)
    mring(p, "metal", frame((0, KNEE_Y + 0.098, 0.074), (1, 0, 0)), 0.011, 0.004, 10, 4)
    # Molinete de roquete por fora da coxa: tambor com o chicote enrolado, roquete,
    # lingueta e a manivela.
    wx = out * 0.124
    mbox(p, "dark", T(out * 0.102, -0.13, 0.03), (0.024, 0.07, 0.06), 0.008, 1)
    drum = axis_frame((wx, -0.13, 0.03), ox)
    mtube(p, "dark", drum, 0.02, 0.034, 12)
    for v in (-0.009, 0.009):
        mring(p, "trim", sub(drum, 0, v, 0), 0.022, 0.006, 12, 5)
    ratchet(p, sub(drum, 0, 0.022, 0), 0.03, 10, 0.009)
    crank = sub(drum, 0, 0.034, 0)
    mbox(p, "metal", sub(crank, 0.024, 0, 0), (0.05, 0.008, 0.012), 0.002, 1)
    mtube(p, "dark", sub(crank, 0.048, 0.012, 0), 0.007, 0.024, 8)
    rope(p, [lo_b + Vector((0.0, 0.0, 0.025)), Vector((out * 0.07, -0.17, 0.07)), Vector((wx - out * 0.01, -0.13, 0.05))], 0.0045, ends=False)
    # O garfo do joelho: as duas faces da verga, redondas no eixo.
    for k in (-1, 1):
        cx = k * 0.074
        mbox(p, "dark", T(cx, KNEE_Y + 0.042, 0.0), (0.022, 0.085, 0.092), 0.008)
        mtube(p, "dark", axis_frame((cx, KNEE_Y, 0), "x"), 0.048, 0.022, 18)


def leg_knee(p):
    """O joelho do GANCHO, na zona "_shin": o eixo de carreta, as anilhas, as cavilhas e o cubo."""
    knee = Vector((0, KNEE_Y, 0))
    # --- joelho: o eixo de carreta, as anilhas e as cavilhas, e o cubo da canela ---
    mtube(p, "metal", axis_frame(knee, "x"), 0.019, 0.215, 10)
    mtube(p, "dark", axis_frame(knee, "x"), 0.052, 0.12, 20, bevel=0.005)
    for k in (-1, 1):
        mring(p, "metal", axis_frame((k * 0.04, KNEE_Y, 0), "x"), 0.053, 0.007, 20, 5)
        mtube(p, "metal", axis_frame((k * 0.092, KNEE_Y, 0), "x"), 0.03, 0.008, 14)
        pin = Vector((k * 0.103, KNEE_Y, 0))
        rod(p, "metal", pin + Vector((0, 0.026, 0)), pin - Vector((0, 0.026, 0)), 0.0045, 6)
        mring(p, "metal", frame(pin + Vector((0, 0.038, 0)), (0, 0, 1)), 0.01, 0.003, 10, 4)


def gancho_leg(p, out):
    """Perna do GANCHO no espaço da perna (pivô da anca na origem, chão em y = -0,64); `out` é o
    lado de fora (+1 direita, -1 esquerda).
    - anca: forquilha de colubrina — a haste roda num casquilho de bronze da bacia (guinada) e
      os munhões da culatra da coxa assentam no garfo, presos por capas com chaveta (arfagem);
    - coxa: verga escura com os calções de lona por cima (três panos cosidos com rebites), a
      liga com o laço da equipa, a talha do joelho atrás e o molinete de roquete por fora;
    - joelho: eixo de carreta com anilhas e cavilhas, o cubo da canela entre as faces do garfo;
    - canela: a bota de cano alto com o canhão largo por cima do joelho, duas correias com
      fivela e, na fenda de trás, as cordas-tendões até ao calcanhar;
    - tornozelo: dobradiça de leme — as fêmeas (cintas de ferro) na bota, o macho (o perno)
      na madre do pé;
    - pé: sola de borracha com cravos, salto, gáspea com biqueira quadrada de latão e a fivela
      grande no peito do pé; a ponta dobra numa charneira."""
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = ANKLE_Y
    mech_parts.LAST_TOE = (TOE_Y, TOE_Z)
    ground = -HIP.y
    ankle = Vector((0, ANKLE_Y, 0))

    with zone(p, "_thigh"):
        leg_thigh(p, out)

    with zone(p, "_shin"):
        leg_knee(p)
        # --- canela: a estrutura escura e a bota de cano alto por cima ---
        mbox(p, "dark", T(0, (KNEE_Y - 0.04 + ANKLE_Y + 0.04) / 2, 0.012), (0.088, (KNEE_Y - 0.04) - (ANKLE_Y + 0.04), 0.08), 0.014)
        shaft = [(ANKLE_Y + 0.03, 0.074), (ANKLE_Y + 0.07, 0.08), (-0.41, 0.094), (-0.35, 0.099), (KNEE_Y - 0.035, 0.1)]
        back = _mir(out, (-248, 66))
        rev_panel(p, "shell", T(0, 0, 0.006), shaft, (ANKLE_Y + 0.03, KNEE_Y - 0.035), back, 0.022, (22, 6))
        # O canhão da bota: abre em sino por cima do joelho, à frente e dos lados, com a borda
        # enrolada e uma fila de tachas; vai com a canela.
        cuff_lo = _mir(out, (-206, 26))
        cuff = [(KNEE_Y - 0.045, 0.1), (KNEE_Y - 0.01, 0.112), (KNEE_Y + 0.025, 0.124), (KNEE_Y + 0.046, 0.13)]
        rev_panel(p, "shell", T(0, 0, 0.004), cuff, (KNEE_Y - 0.045, KNEE_Y + 0.046), cuff_lo, 0.016, (20, 5))
        arc_tube(p, "trim", T(0, KNEE_Y + 0.046, 0.004), 0.131, 0.0095, cuff_lo[0], cuff_lo[1], 22, 6)
        mring(p, "rubber", T(0, KNEE_Y - 0.045, 0.006), 0.1, 0.008, 22, 4)
        for i in range(7):
            lon = cuff_lo[0] + (cuff_lo[1] - cuff_lo[0]) * (i + 0.5) / 7
            a = math.radians(lon)
            rivet(p, (0.119 * math.cos(a), KNEE_Y + 0.012, 0.004 + 0.119 * math.sin(a)), (math.cos(a), -0.3, math.sin(a)), 0.0055)
        # Duas correias com fivela no lado de fora.
        for y, r in ((-0.35, 0.093), (-0.46, 0.084)):
            strap_ring(p, (0, y, 0.006), r, back, 0.024)
            buckle(p, plane((out * (r + 0.012), y, 0.006), (out, 0, 0), (0, 0, -out)), 0.04, 0.032)
        # Na fenda de trás: as duas cordas-tendões do joelho ao calcanhar, com o passa-cabos.
        for u in (-0.022, 0.022):
            rope(p, [(u, KNEE_Y - 0.05, 0.062), (u * 1.2, -0.4, 0.08), (u, ANKLE_Y + 0.045, 0.066)], 0.0062, per=5)
        mbox(p, "metal", T(0, -0.4, 0.09), (0.07, 0.016, 0.014), 0.004, 1)
        # --- tornozelo: as fêmeas da dobradiça de leme (cintas de ferro com olhal) ---
        mring(p, "dark", T(0, ANKLE_Y + 0.036, 0.006), 0.085, 0.01, 22, 5)
        for k in (-1, 1):
            cx = k * 0.066
            mbox(p, "dark", T(cx, ANKLE_Y + 0.046, 0.0), (0.013, 0.08, 0.034), 0.004)
            mtube(p, "dark", axis_frame((cx, ANKLE_Y, 0), "x"), 0.028, 0.014, 16)
            for y in (0.03, 0.062):
                rivet(p, (cx + k * 0.007, ANKLE_Y + y, 0.0), (k, 0, 0), 0.0055)

    with zone(p, "_foot"):
        # --- o macho da dobradiça: a madre do pé, o perno e as cabeças ---
        mtube(p, "dark", axis_frame(ankle, "x"), 0.033, 0.104, 16, bevel=0.004)
        for k in (-1, 1):
            mring(p, "metal", axis_frame((k * 0.036, ANKLE_Y, 0), "x"), 0.034, 0.006, 16, 4)
        mtube(p, "metal", axis_frame(ankle, "x"), 0.012, 0.165, 8)
        for k in (-1, 1):
            mk.dome(p, "metal", axis_frame((k * 0.0825, ANKLE_Y, 0), "x" if k > 0 else "-x"), 0.017, 0.01, 10, 3)
        mbox(p, "dark", T(0, (ANKLE_Y + ground + 0.07) / 2 - 0.01, 0.0), (0.07, ANKLE_Y - (ground + 0.07) + 0.01, 0.07), 0.01)
        # --- pé: sola com cravos, salto, a bota (gáspea e contraforte numa peça), a correia do
        # peito do pé com a fivela grande. A ponta (os dedos) é peça à parte: dobra na charneira
        # TOE quando o calcanhar levanta, e fica no chão até ao fim da passada ---
        base = ground + 0.036
        boot = [(0.136, 0.062, 0.042), (0.112, 0.078, 0.058), (0.05, 0.086, 0.066), (-0.03, 0.09, 0.064),
                (-0.11, 0.094, 0.054), (TOE_Z + 0.002, 0.094, 0.05)]
        _sole(p, ground, [(0.112, TOE_Z + 0.002), (0.112, -0.1), (0.104, 0.06), (0.09, 0.122), (0.07, 0.138),
                          (-0.07, 0.138), (-0.09, 0.122), (-0.104, 0.06), (-0.112, -0.1), (-0.112, TOE_Z + 0.002)])
        # O salto: camadas de couro escuro debaixo do calcanhar, à vista de lado.
        mbox(p, "dark", T(0, ground + 0.042, 0.083), (0.15, 0.024, 0.1), 0.008, 1)
        loft(p, "shell", T(0, 0, 0), [(z, w, h, base) for z, w, h in boot])
        # A correia do peito do pé, a lingueta e a fivela grande.
        loft(p, "rubber", T(0, 0, 0), [(-0.092, 0.095, 0.071, base - 0.002), (-0.058, 0.094, 0.072, base - 0.002)])
        mbox(p, "shell", sub(T(0, base + 0.074, -0.03), rot=(-28, 0, 0)), (0.07, 0.012, 0.07), 0.006, 1)
        buckle(p, plane((0, base + 0.075, -0.076), (0, 1, -0.15), (1, 0, 0)), 0.066, 0.05, 0.008)
        # O contraforte do calcanhar: uma tacha de cada lado e a costura de trás.
        for k in (-1, 1):
            rivet(p, (k * 0.077, base + 0.032, 0.1), (k, 0, 0.3), 0.006)
        mbox(p, "dark", T(0, base + 0.026, 0.139), (0.012, 0.04, 0.006), 0.002, 1)

    with zone(p, "_toe"):
        # --- os dedos: a ponta da bota com a biqueira quadrada de latão, a sola da frente com
        # os cravos e a charneira (o pino de latão de lado a lado, por baixo da costura) ---
        toe = [(TOE_Z - 0.002, 0.094, 0.05), (-0.19, 0.094, 0.046), (-0.25, 0.09, 0.04), (-0.278, 0.084, 0.036),
               (-0.294, 0.074, 0.032)]
        _sole(p, ground, [(-0.08, -0.302), (0.08, -0.302), (0.1, -0.29), (0.108, -0.25), (0.111, TOE_Z - 0.002),
                          (-0.111, TOE_Z - 0.002), (-0.108, -0.25), (-0.1, -0.29)])
        loft(p, "shell", T(0, 0, 0), [(z, w, h, base) for z, w, h in toe])
        cap = toe[-3:]
        loft(p, "metal", T(0, 0, 0), [(z - (0.005 if i == len(cap) - 1 else 0.0), w + 0.005, h + 0.005, base - 0.001)
                                      for i, (z, w, h) in enumerate(cap)])
        loft(p, "metal", T(0, 0, 0), [(TOE_Z - 0.006, 0.097, 0.053, base - 0.001), (TOE_Z - 0.016, 0.097, 0.052, base - 0.001)])
        mtube(p, "metal", axis_frame((0, TOE_Y, TOE_Z), "x"), 0.009, 0.232, 8)
        for k in (-1, 1):
            mk.dome(p, "metal", axis_frame((k * 0.116, TOE_Y, TOE_Z), "x" if k > 0 else "-x"), 0.012, 0.007, 8, 2)


def _sole(p, ground, outline):
    """Um troço de sola de borracha com a vira de latão por cima e os cravos à volta."""
    extruded(p, "rubber", sub(T(0, ground + 0.015, 0), rot=(90, 0, 0)), outline, 0.03)
    mid_z = sum(z for _, z in outline) / len(outline)
    extruded(p, "metal", sub(T(0, ground + 0.033, 0), rot=(90, 0, 0)), [(x * 0.95, mid_z + (z - mid_z) * 0.96) for x, z in outline], 0.007)
    for i, (x, z) in enumerate(outline):
        x2, z2 = outline[(i + 1) % len(outline)]
        nrm = Vector((z2 - z, 0, -(x2 - x)))
        if nrm.length < 0.03 or (abs(z - TOE_Z) < 0.006 and abs(z2 - TOE_Z) < 0.006):
            continue   # o corte da charneira fica escondido entre o pé e os dedos
        nrm.normalize()
        for t in (0.3, 0.7):
            px, pz = x + (x2 - x) * t, z + (z2 - z) * t
            mtube(p, "metal", frame(Vector((px, ground + 0.013, pz)) + nrm * 0.001, nrm), 0.0062, 0.006, 6)


# ======================================================================================
# Tronco: a pipa de rum, o cabrestante da cintura e o baú do tesouro na bacia
# ======================================================================================
from mech_cast import (G_CAPE_R, G_CAPE_Y, G_CASK, G_CASK_LAT, G_CHEST, GH_C, GH_EYE, GH_R, cone_mark,
                       dagged_panel, ell_point, screen_well, scaled)
from mech_kit import charging_port, inspection_label, serial
from mech_parts import core_round

CHEST_Y = (0.62, 0.755)         # o baú da bacia, de baixo a cima
CHEST_W, CHEST_D = 0.34, 0.24
CAPSTAN_Y = (0.755, 0.872)      # o cabrestante, do baú ao fundo da pipa


def _cask_mark(c, lat, lon):
    q, n = ell_point(c, G_CASK, lat, lon)
    return plane(q, n, (math.sin(math.radians(lon)), 0, -math.cos(math.radians(lon))))


def pirate_cask(p, negro=False):
    """A pipa: chassis escuro, tampos com aros de latão, oito aduelas vermelhas, dois arcos com
    cravos, a vigia do núcleo com charneira e fecho, a espicha de latão, o batoque, o talabarte
    de couro com a fivela e a capa de placas na verga das costas (com os braços da verga).
    `negro`: o GANCHO NEGRO, com a capa negra mais rasgada e a caveira em néon ao meio."""
    c = G_CHEST
    ex, ey, ez = G_CASK
    top_y = ey * math.sin(math.radians(G_CASK_LAT))
    rim_r = ex * math.cos(math.radians(G_CASK_LAT))
    flat = scaled(c, 1.0, 1.0, ez / ex)
    cask = scaled(c, ex, ey, ez)
    prof = [(0.0, -top_y)]
    for a in range(-G_CASK_LAT, G_CASK_LAT + 1, 10):
        prof.append(((ex - 0.035) * math.cos(math.radians(a)), ey * math.sin(math.radians(a))))
    lathe(p, "dark", flat, prof + [(0.0, top_y)], 26)
    for s_ in (-1, 1):
        lid = sub(flat, 0, s_ * top_y, 0)
        mtube(p, "dark", lid, rim_r - 0.012, 0.03, 26)
        mring(p, "metal", lid, rim_r + 0.002, 0.016, 32, 6)
    staves = ((-70, -40), (-36, -8), (8, 40), (44, 84), (96, 136), (140, 172), (188, 218), (222, 250))
    for lo in staves:
        sphere_panel(p, "shell", cask, 1.0, (-38, 38), lo, 0.11, (6, 8), gap=0.0)
    # Dois arcos de latão (um abaixo e outro acima do meio), com um cravo em cada aduela.
    for hoop_y in (-0.11, 0.13):
        hoop_r = ex * math.sqrt(1.0 - (hoop_y / ey) ** 2) + 0.012
        mring(p, "metal", sub(flat, 0, hoop_y, 0), hoop_r, 0.012, 36, 6)
        for lo in staves:
            a = math.radians((lo[0] + lo[1]) / 2)
            q = Vector((c.x + math.cos(a) * (hoop_r + 0.01), c.y + hoop_y, c.z + math.sin(a) * (hoop_r + 0.01) * ez / ex))
            mtube(p, "metal", frame(q, (math.cos(a), 0, math.sin(a) * ex / ez)), 0.009, 0.01, 6)
    # O núcleo: a vigia redonda recuada entre as aduelas da frente, com charneira e fecho.
    pos, n = ell_point(c, G_CASK, 3, -90, 0.0)
    core = axis_frame(pos, "-z")
    core_round(p, core, 0.052, frame_role="metal")
    mtube(p, "dark", sub(core, -0.082, 0.0, 0.0, rot=(90, 0, 0)), 0.01, 0.045, 8)
    mbox(p, "metal", sub(core, 0.082, 0.006, 0.0), (0.02, 0.016, 0.03), 0.004, 1)
    serial(p, _cask_mark(c, 20, -55), "07", 0.03)
    inspection_label(p, _cask_mark(c, -20, 24), 0.06, 0.035)
    # A espicha de latão na aduela da frente, à esquerda, com a torneira em T.
    q, nq = ell_point(c, G_CASK, -22, -122)
    spigot = frame(q, nq)
    mtube(p, "metal", sub(spigot, 0, 0.012, 0), 0.016, 0.024, 12)
    mtube(p, "metal", sub(spigot, 0, 0.04, 0), 0.011, 0.04, 10)
    lathe(p, "metal", sub(spigot, 0, 0.058, 0), [(0.011, 0.0), (0.016, 0.006), (0.013, 0.016), (0.0, 0.018)], 10)
    mtube(p, "metal", sub(spigot, 0, 0.03, 0.016, rot=(90, 0, 0)), 0.005, 0.03, 6)
    mtube(p, "metal", sub(spigot, 0, 0.03, 0.032, rot=(0, 0, 90)), 0.006, 0.034, 6)
    # O batoque (a rolha de madeira do barril) atrás, com o aro de latão: onde antes se carregava.
    q, nq = ell_point(c, G_CASK, -12, 203)
    bung = frame(q, nq)
    mring(p, "metal", bung, 0.028, 0.006, 16, 4)
    mtube(p, "dark", sub(bung, 0, 0.006, 0), 0.024, 0.016, 14, bevel=0.003)
    mk.dome(p, "dark", sub(bung, 0, 0.014, 0), 0.02, 0.008, 12, 3)
    # O talabarte: a correia larga que desce do ombro esquerdo à anca direita, por cima da pipa
    # e por baixo da vigia, com a fivela grande de latão e as tachas.
    path = []
    for i in range(15):
        t = i / 14
        lat = 34 - 66 * t - 10 * math.sin(math.pi * t)
        lon = -150 + 118 * t
        path.append(ell_point(c, G_CASK, lat, lon, 0.004))
    for (q0, n0), (q1, n1) in zip(path, path[1:]):
        mid = (q0 + q1) / 2
        nn = (n0 + n1).normalized()
        along = (q1 - q0)
        mbox(p, "rubber", frame(mid, nn, front=along), (0.07, 0.008, along.length + 0.004), 0.002, 1)
    for k in (2, 5, 9, 12):
        q, nq = path[k]
        rivet(p, q + nq * 0.004, nq, 0.006)
    q, nq = path[7]
    along = (path[8][0] - path[6][0]).normalized()
    buckle(p, plane(q + nq * 0.004, nq, along), 0.06, 0.07, 0.009)
    # A verga curva às costas (três suportes até ao chassis) e a capa de placas pendurada em
    # olhais: protege as costas e as ancas e baloiça com o passo.
    # (o GANCHO NEGRO tem a verga mais larga e uma capa maior, de cinco panos até aos joelhos)
    yard = (24, 156) if negro else (34, 146)
    for lon in ((36, 90, 144) if negro else (42, 90, 138)):
        a = math.radians(lon)
        d = Vector((math.cos(a), 0.0, math.sin(a)))
        mbox(p, "dark", frame(Vector((0.0, G_CAPE_Y, c.z)) + d * 0.285, d), (0.05, 0.12, 0.05), 0.01)
        mring(p, "dark", frame(Vector((0.0, G_CAPE_Y, c.z)) + d * G_CAPE_R, Vector((-d.z, 0.0, d.x))), 0.026, 0.009, 14, 4)
    arc_tube(p, "metal", T(0.0, G_CAPE_Y, c.z), G_CAPE_R, 0.018, yard[0], yard[1], 26, 8)
    for lon in yard:
        a = math.radians(lon)
        ball(p, "metal", (G_CAPE_R * math.cos(a), G_CAPE_Y, c.z + G_CAPE_R * math.sin(a)), 0.026, 12)
    top = G_CAPE_Y - 0.035
    flare = G_CAPE_R + (0.2 if negro else 0.11)
    cape_role, teeth, depth = ("dark", 2, 0.12) if negro else ("trim", 2, 0.07)
    panels = (((28, 52), 0.36), ((55, 78), 0.3), ((81, 99), 0.26), ((102, 125), 0.31), ((128, 152), 0.37)) if negro \
        else (((44, 74), 0.53), ((77, 103), 0.47), ((106, 136), 0.55))
    for lo, bottom in panels:
        h = top - bottom
        origin = (0.0, (top + bottom) / 2, c.z)
        dagged_panel(p, cape_role, origin, flare, G_CAPE_R + 0.004, h, lo, 0.022, teeth=teeth, depth=depth)
        strap_r = G_CAPE_R + 0.004 + (flare - G_CAPE_R - 0.004) * 0.09 + 0.012
        cyl_panel(p, "shell", T(0.0, top - 0.045, c.z), strap_r, 0.06, (lo[0] - 1, lo[1] + 1), 0.014, (10, 1), gap=0.0,
                  radius_top=strap_r - (flare - G_CAPE_R - 0.004) * 0.06 / h)
        for t in (0.25, 0.75):
            lon = lo[0] + (lo[1] - lo[0]) * t
            a = math.radians(lon)
            d = Vector((math.cos(a), 0.0, math.sin(a)))
            eye = Vector((0.0, G_CAPE_Y, c.z)) + d * G_CAPE_R
            mring(p, "dark", frame(eye, Vector((-d.z, 0.0, d.x))), 0.029, 0.007, 14, 4)
            mbox(p, "dark", frame(eye + Vector((0, -0.04, 0)) + d * 0.004, d), (0.032, 0.006, 0.03), 0.004, 1)
            for u in (-1, 1):
                q = cone_mark((0.0, top - 0.045, c.z), strap_r, strap_r - (flare - G_CAPE_R - 0.004) * 0.06 / h, 0.06, lon + u * 2.6, 0.0, 0.0)
                screw(p, q, 0.0, 0.0, 0.007)
    mid_h = top - 0.47
    if negro:
        # A bandeira negra às costas: a caveira e os ossos em néon no pano do meio.
        low = panels[2][1]
        skull_emblem(p, cone_mark((0.0, (top + low) / 2, c.z), flare, G_CAPE_R + 0.004, top - low, 90, 0.04, 0.004),
                     2.9, bone="glow", sockets="dark")
    else:
        warning(p, cone_mark((0.0, (top + 0.47) / 2, c.z), flare, G_CAPE_R + 0.004, mid_h, 90, -mid_h / 2 + 0.16, 0.002), 0.05)
    # Os braços da verga: de cada ponta, uma corda desce a um moitão e a uma malagueta de latão
    # presa ao arco de cima da pipa (seguram a verga quando o tronco roda).
    for side in (-1, 1):
        a = math.radians(yard[0] if side > 0 else yard[1])
        tip = Vector((G_CAPE_R * math.cos(a), G_CAPE_Y, c.z + G_CAPE_R * math.sin(a)))
        cleat = Vector((side * 0.27, c.y + 0.13, c.z + 0.08))
        blk = tip.lerp(cleat, 0.45) + Vector((0, -0.01, 0))
        rope(p, [tip + Vector((0, -0.02, 0)), blk + Vector((0, 0.025, 0))], 0.0055, per=4)
        block(p, frame(blk, (tip - cleat).normalized(), front=(side, 0, 0)), 0.044, 0.03, 0.022)
        rope(p, [blk - (tip - cleat).normalized() * 0.025, cleat], 0.0055, per=4)
        rod(p, "metal", cleat + Vector((0, 0.0, -0.012)), cleat + Vector((0, 0.0, 0.016)), 0.006, 8)
        ball(p, "metal", cleat + Vector((0, 0.0, 0.02)), 0.009, 8)


def capstan(p):
    """A cintura é um cabrestante: o tambor roda o tronco sobre a bacia. Tampo com as caixas das
    barras e duas barras cruzadas com ponteiras de latão; o tambor cintado com os gatos (as
    costelas) e três voltas da amarra enroladas; em baixo, a coroa dentada de latão onde batem
    os linguetes, presos ao baú."""
    y0, y1 = CAPSTAN_Y
    z = 0.02
    head = T(0, y1 - 0.014, z)
    mtube(p, "dark", head, 0.19, 0.028, 28, bevel=0.006)
    mring(p, "metal", head, 0.19, 0.008, 28, 4)
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        mbox(p, "rubber", T(math.cos(a) * 0.165, y1 - 0.014, z + math.sin(a) * 0.165) @ Matrix.Rotation(-a, 4, "Y"), (0.03, 0.03, 0.026), 0.003, 1)
    for a_deg in (45, 135):
        a = math.radians(a_deg)
        d = Vector((math.cos(a), 0, math.sin(a)))
        for s_ in (-1, 1):
            root = Vector((0, y1 - 0.014, z)) + d * s_ * 0.165
            tip = Vector((0, y1 - 0.014, z)) + d * s_ * 0.255
            rod(p, "dark", root, tip, 0.012, 8)
            mtube(p, "metal", frame(tip, d * s_), 0.0135, 0.02, 8)
    # O tambor: cinturado (mais estreito no meio, para a amarra não fugir), os gatos à volta.
    lathe(p, "dark", T(0, 0, z), [(0.15, y0 + 0.012), (0.128, (y0 + y1) / 2), (0.15, y1 - 0.028)], 22)
    for i in range(10):
        a = math.radians(i * 36)
        mid = Vector((math.cos(a) * 0.14, (y0 + y1) / 2 - 0.008, z + math.sin(a) * 0.14))
        mbox(p, "shell", frame(mid, (0, 1, 0), front=(math.cos(a), 0, math.sin(a))), (0.022, (y1 - y0) - 0.05, 0.026), 0.004, 1)
    # Três voltas de amarra (corda) à volta da cintura do tambor.
    turns = []
    for i in range(49):
        t = i / 48
        a = t * math.tau * 3 + 0.6
        turns.append((math.cos(a) * 0.15, y0 + 0.03 + t * 0.05, z + math.sin(a) * 0.15))
    rope(p, turns, 0.0085, per=2)
    # A coroa dentada e os quatro linguetes.
    ring = T(0, y0 + 0.008, z)
    mtube(p, "metal", ring, 0.172, 0.016, 32)
    for i in range(20):
        a = i / 20 * math.tau
        mbox(p, "metal", sub(ring, math.cos(a) * 0.178, 0, math.sin(a) * 0.178, rot=(0, -math.degrees(a) - 25, 0)), (0.016, 0.016, 0.012), 0.0, 1)
    for i in range(4):
        a = math.radians(45 + i * 90)
        pin = Vector((math.cos(a) * 0.205, y0 + 0.008, z + math.sin(a) * 0.205))
        mtube(p, "dark", T(*pin), 0.011, 0.03, 8)
        tang = Vector((-math.sin(a), 0, math.cos(a)))
        mbox(p, "dark", frame(pin + tang * 0.02 + Vector((math.cos(a), 0, math.sin(a))) * -0.01, (0, 1, 0), front=tang), (0.014, 0.012, 0.042), 0.003, 1)


def treasure_chest(p):
    """A bacia é um baú do tesouro: caixa de madeira escura com cintas e cantoneiras de latão,
    a fechadura acesa à frente, os casquilhos de bronze das ancas por baixo (onde rodam as
    hastes das forquilhas) e a faixa de pirata na cor da equipa, com o nó e as pontas à
    esquerda."""
    y0, y1 = CHEST_Y
    w, d = CHEST_W, CHEST_D
    cy = (y0 + y1) / 2
    h = y1 - y0
    box = T(0, cy, 0.0)
    mbox(p, "dark", box, (w, h, d), 0.022, 2)
    # A tampa (a orla de cima um pouco mais larga) e a junta entre a tampa e a caixa.
    mbox(p, "shell", T(0, y1 - 0.022, 0.0), (w + 0.014, 0.04, d + 0.014), 0.012, 1)
    mbox(p, "rubber", T(0, y1 - 0.044, 0.0), (w + 0.004, 0.006, d + 0.004), 0.002, 1)
    # Cintas de latão (duas à frente, duas atrás, a passar por cima) e as cantoneiras.
    for u in (-0.09, 0.09):
        for s_ in (-1, 1):
            mbox(p, "metal", T(u, cy, s_ * (d / 2 + 0.004)), (0.04, h + 0.006, 0.008), 0.002, 1)
            for v in (-0.045, 0.0, 0.045):
                rivet(p, (u, cy + v, s_ * (d / 2 + 0.008)), (0, 0, s_), 0.0055)
        mbox(p, "metal", T(u, y1 + 0.001, 0.0), (0.04, 0.008, d + 0.02), 0.002, 1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for sy in (-1, 1):
                corner = Vector((sx * (w / 2 + 0.003), cy + sy * (h / 2 - 0.02), sz * (d / 2 + 0.003)))
                mbox(p, "metal", T(*(corner + Vector((-sx * 0.02, 0, 0)))), (0.05, 0.04, 0.008), 0.003, 1)
                mbox(p, "metal", T(*(corner + Vector((0, 0, -sz * 0.02)))), (0.008, 0.04, 0.05), 0.003, 1)
    # A fechadura: o espelho de latão em escudo, o buraco da chave aceso e a aldraba.
    lock = T(0, cy + 0.004, -d / 2 - 0.006)
    mbox(p, "metal", lock, (0.07, 0.08, 0.01), 0.008, 1)
    mtube(p, "glow", sub(lock, 0, 0.012, -0.005, rot=(90, 0, 0)), 0.009, 0.004, 10)
    mbox(p, "glow", sub(lock, 0, -0.004, -0.007), (0.006, 0.02, 0.004), 0.001, 1)
    mbox(p, "metal", T(0, y1 - 0.01, -d / 2 - 0.012), (0.03, 0.05, 0.008), 0.004, 1)
    mring(p, "metal", frame((0, y1 - 0.04, -d / 2 - 0.018), (1, 0, 0)), 0.012, 0.004, 10, 4)
    # Os casquilhos das ancas por baixo do baú.
    for side in (-1, 1):
        sock = T(side * HIP.x, y0 - 0.004, 0.0)
        mtube(p, "metal", sock, 0.04, 0.014, 18)
        mring(p, "metal", sub(sock, 0, -0.008, 0), 0.036, 0.006, 16, 4)
        bolts(p, sub(sock, 0, -0.01, 0), 0.03, 4, size=0.006, proud=0.002)
    # A faixa (na cor da equipa): uma volta por cima da tampa e o nó à esquerda, com as pontas.
    mbox(p, "team", T(0, y1 - 0.012, 0.0), (w + 0.024, 0.02, d + 0.024), 0.006, 1)
    knot = Vector((-w / 2 - 0.02, y1 - 0.01, -0.07))
    ball(p, "team", knot, 0.03, 12)
    for k, (dz, tilt) in enumerate(((-0.025, 8), (0.02, -6))):
        mbox(p, "team", sub(T(*(knot + Vector((-0.006, -0.085, dz)))), rot=(tilt, 0, 6)), (0.014, 0.15, 0.04), 0.006, 1)


def pirate_torso(p, negro=False):
    pirate_cask(p, negro)
    capstan(p)
    treasure_chest(p)


def pirate_hull(p, peak=True, name="gancho3_hull", negro=False):
    """O GANCHO de um olho só: a pipa fecha-se na cúpula de chapa com a vigia do olho à frente
    e a luneta presa ao lado direito; `peak=False` sem o bico de trás (o GANCHO NEGRO usa o
    tricórnio por cima); `negro`: a capa negra com a caveira em néon."""
    pirate_torso(p, negro)
    c = GH_C
    r = GH_R
    eye_y = c.y + 0.1
    eye_z = -math.sqrt(r * r - 0.1 * 0.1) + 0.012
    mk.HEADS[name] = {"top": round(c.y + r + 0.04, 3), "center": round(eye_y, 3), "aspect": 1.0}
    base = T(*c)
    ball(p, "dark", c, r - 0.03, 22)
    for lo in ((-60, 20), (24, 96), (100, 176), (180, 238)):
        sphere_panel(p, "trim", base, r, (4, 86), lo, 0.03, (8, 6), gap=0.008)
    sphere_panel(p, "trim", base, r, (50, 86), (-124, -56), 0.03, (6, 3), gap=0.008)
    sphere_panel(p, "trim", base, r, (4, 8), (-124, -56), 0.03, (6, 2), gap=0.004)
    arc_tube(p, "rubber", sub(base, 0, r * math.sin(math.radians(6)), 0), r * math.cos(math.radians(6)) + 0.004, 0.009, -150, -30, 18, 6)
    eye = axis_frame((0, eye_y, eye_z), "-z")
    mtube(p, "dark", sub(eye, 0, -0.03, 0), 0.085, 0.07, 24, caps=False)
    mring(p, "metal", sub(eye, 0, 0.008, 0), 0.082, 0.014, 28, 6)
    bolts(p, sub(eye, 0, 0.018, 0), 0.082, 6, size=0.007, phase=0.3)
    # O poço escuro da vigia (o mesmo de screen_well) e o ecrã do olho 2,4 cm mais à frente: lá
    # atrás, a bola escura da cúpula tapava o terço de baixo do olho (e das emoções). Assim fica
    # à frente dela e atrás do aro de latão.
    mbox(p, "dark", T(0, eye_y, eye_z + 0.044), (GH_EYE[0] + 0.04, GH_EYE[1] + 0.04, 0.04), 0.012, 1)
    p.screen((0, eye_y, eye_z - 0.0015), GH_EYE, bulge=0.01)
    tip = Vector((0.0, math.cos(math.radians(40)), math.sin(math.radians(40))))
    if peak:
        top = frame(c + Vector((0, r * math.sin(math.radians(68)), r * math.cos(math.radians(68)))), tip)
        lathe(p, "trim", top, [(0.0, -0.04), (0.075, -0.04), (0.062, 0.02), (0.036, 0.07), (0.014, 0.098), (0.0, 0.104)], 18)
        ball(p, "glow", at(top, 0, 0.1, 0), 0.013, 10)
    for side in (-1, 1):
        hub = axis_frame((side * (r - 0.004), c.y + 0.06, c.z), "x" if side > 0 else "-x")
        mtube(p, "metal", hub, 0.045, 0.024, 18, bevel=0.004)
        bolts(p, sub(hub, 0, 0.013, 0), 0.032, 4, size=0.006)
    mbox(p, "dark", T(r + 0.03, c.y + 0.06, c.z - 0.055), (0.05, 0.036, 0.1), 0.008, 1)
    scope = axis_frame((r + 0.052, c.y + 0.07, c.z - 0.13), "-z")
    mtube(p, "metal", scope, 0.03, 0.15, 16, bevel=0.004)
    mring(p, "dark", sub(scope, 0, -0.03, 0), 0.031, 0.006, 16, 4)
    mtube(p, "metal", sub(scope, 0, 0.1, 0), 0.024, 0.06, 14)
    mtube(p, "dark", sub(scope, 0, 0.14, 0), 0.029, 0.024, 16)
    mtube(p, "glow", sub(scope, 0, 0.153, 0), 0.02, 0.004, 12)
    sphere_panel(p, "team", base, r + 0.004, (60, 80), (-97, -83), 0.008, (2, 4), gap=0.0)


# ======================================================================================
# Ombros: munhão de arfagem no suporte, pescoço de cisne até ao pino do braço, as lamelas de
# casaca de oficial e as franjas de latão das dragonas
# ======================================================================================
SHOULDER_Y = GANCHO["shoulder_y"]
E_R = GANCHO["elbow_r"]
E_L = GANCHO["elbow_l"]
W_L = GANCHO["wrist_l"]


def arm_pin(side):
    return Vector((side * 0.42, SHOULDER_Y - 0.115, 0.01))


def pirate_shoulders(p):
    for side in (-1, 1):
        shoulder_mount(p, side)
        epaulette(p, side)


def shoulder_mount(p, side):
    """O mecanismo de um ombro (igual no GANCHO e no GANCHO NEGRO): o suporte, o munhão de
    arfagem com a capa, o pescoço de cisne e o pino do braço."""
    y = SHOULDER_Y
    sx = "x" if side > 0 else "-x"
    mbox(p, "dark", T(side * 0.3, y, 0.01), (0.06, 0.17, 0.18), 0.018)
    for v in (-1, 1):
        for w in (-1, 1):
            rivet(p, (side * 0.331, y + v * 0.06, 0.01 + w * 0.06), (side, 0, 0), 0.0065)
    # Munhão de arfagem: o tambor de bronze no suporte, preso pela capa com chaveta.
    hub = axis_frame((side * 0.35, y, 0.01), sx)
    mtube(p, "metal", hub, 0.058, 0.044, 20, bevel=0.005)
    mtube(p, "dark", sub(hub, 0, 0.024, 0), 0.03, 0.01, 14)
    trunnion_cap(p, (side * 0.35, y, 0.01), side, 0.062)
    # O pescoço de cisne (o garlindéu de uma retranca) até ao nó do braço.
    bar(p, [(side * 0.37, y, 0.01), (side * 0.405, y - 0.01, 0.01), (side * 0.427, y - 0.05, 0.01), (side * 0.423, y - 0.09, 0.01)], 0.022, "dark")
    pin = arm_pin(side)
    for dz in (-1, 1):
        mbox(p, "dark", T(pin.x, pin.y + 0.028, 0.01 + dz * 0.046), (0.06, 0.07, 0.02), 0.008)
    mtube(p, "metal", axis_frame(pin, "z"), 0.014, 0.12, 8)
    for dz in (-1, 1):
        mk.dome(p, "metal", axis_frame(pin + Vector((0, 0, dz * 0.06)), "z" if dz > 0 else "-z"), 0.02, 0.01, 10, 3)


def epaulette(p, side):
    """A dragona do GANCHO: as lamelas de casaca de oficial, a fita da equipa e a franja de latão."""
    y = SHOULDER_Y
    # As lamelas (dobras de casaca de oficial), presas por rebites nas pontas.
    m = T(side * 0.425, y + 0.02, 0.01)
    a0, a1 = (-90, 90) if side > 0 else (90, 270)
    for i, (lat, rad, role) in enumerate((((56, 88), 0.18, "shell"), ((33, 60), 0.172, "shell"), ((10, 37), 0.164, "trim"))):
        sphere_panel(p, role, m, rad, lat, (a0 - 18 - i * 7, a1 + 18 + i * 7), 0.026, (12, 3), gap=0.004)
        for end in (a0 - 14 - i * 7, a1 + 14 + i * 7):
            la, lo = math.radians((lat[0] + lat[1]) / 2), math.radians(end)
            q = at(m, rad * math.cos(la) * math.cos(lo), rad * math.sin(la), rad * math.cos(la) * math.sin(lo))
            screw(p, frame(q, q - at(m)), 0.0, 0.0, 0.008)
    mbox(p, "team", T(side * 0.437, y + 0.197, 0.01), (0.07, 0.01, 0.1), 0.004, 1)
    mk.dome(p, "metal", T(side * 0.437, y + 0.198, -0.075), 0.014, 0.008, 10, 3)
    # A franja da dragona: cordões de latão pendurados da orla da lamela de baixo.
    lat = math.radians(10)
    for k in range(15):
        lo = math.radians(a0 + 6 + (a1 - a0 - 12) * k / 14)
        q = at(m, 0.166 * math.cos(lat) * math.cos(lo), 0.166 * math.sin(lat), 0.166 * math.cos(lat) * math.sin(lo))
        out = (q - at(m)).normalized()
        end = q + Vector((out.x * 0.014, -0.064 - 0.01 * (k % 2), out.z * 0.014))
        rod(p, "metal", q, end, 0.0052, 6)
        ball(p, "metal", end, 0.0085, 8)


# ======================================================================================
# Braços de cima (os dois): retrancas forradas de casaca, com a corda-tendão e o cotovelo de
# eixo de carreta; e o braço esquerdo com a mão de luva
# ======================================================================================
def pirate_upper_arm(p, side, elbow):
    pin = arm_pin(side)
    mtube(p, "dark", axis_frame(pin, "z"), 0.03, 0.072, 12)
    rod(p, "dark", pin, elbow + Vector((0, 0.05, 0)), 0.034, 12)
    d = elbow - pin
    arm = frame(pin.lerp(elbow, 0.52), d)
    length = d.length
    lathe(p, "shell", arm, [(0.06, -length * 0.3), (0.074, -length * 0.22), (0.078, length * 0.12), (0.07, length * 0.3)], 18)
    for v in (-length * 0.3, length * 0.3):
        mring(p, "metal", sub(arm, 0, v, 0), 0.068 if v > 0 else 0.062, 0.007, 18, 4)
    seizing(p, pin.lerp(elbow, 0.16), d, 0.036, "trim")
    # A corda-tendão: do nó do ombro, pela frente, a uma roldana de latão no cotovelo.
    sheave = elbow + Vector((0, 0.0, -0.05))
    rope(p, [pin + Vector((0, -0.015, -0.04)), pin.lerp(elbow, 0.5) + Vector((0, 0, -0.085)), sheave + Vector((0, 0.03, -0.012))], 0.0055)
    mtube(p, "metal", frame(sheave, (1, 0, 0)), 0.022, 0.012, 14)
    mtube(p, "dark", frame(sheave, (1, 0, 0)), 0.008, 0.03, 8)
    # O cotovelo: eixo de carreta com anilhas e cavilhas, o cubo do antebraço entre elas.
    mtube(p, "dark", axis_frame(elbow, "x"), 0.045, 0.1, 18, bevel=0.005)
    mtube(p, "metal", axis_frame(elbow, "x"), 0.016, 0.17, 8)
    for k in (-1, 1):
        mring(p, "metal", axis_frame(elbow + Vector((k * 0.036, 0, 0)), "x"), 0.046, 0.006, 16, 4)
        mtube(p, "metal", axis_frame(elbow + Vector((k * 0.074, 0, 0)), "x"), 0.026, 0.007, 12)
        lp = elbow + Vector((k * 0.083, 0, 0))
        rod(p, "metal", lp + Vector((0, 0.022, 0)), lp - Vector((0, 0.022, 0)), 0.004, 6)
        mring(p, "metal", frame(lp + Vector((0, 0.032, 0)), (0, 0, 1)), 0.008, 0.0028, 8, 4)


def glove_hand(p, m, side=1, s=1.15):
    """Mão de luva de couro de capitão: palma acolchoada, as costas com a placa de latão e os
    rebites dos nós, quatro dedos grossos meio fechados e o polegar a fazer pinça. `m`: origem no
    pulso, +Y para os dedos, -Z para a palma, o polegar para +X*side."""
    palm = sub(m, 0, 0.056 * s, 0)
    mbox(p, "dark", palm, (0.1 * s, 0.1 * s, 0.05 * s), 0.02 * s, 2)
    mbox(p, "metal", sub(palm, 0, 0.006 * s, 0.026 * s), (0.07 * s, 0.064 * s, 0.008 * s), 0.004 * s, 1)
    for u in (-1, 1):
        for v in (-1, 1):
            rivet(p, at(palm, u * 0.026 * s, 0.006 * s + v * 0.022 * s, 0.031 * s), at(palm, 0, 0, 1) - at(palm), 0.0045 * s)
    # O punho da luva a abrir para o canhão da manga.
    lathe(p, "dark", sub(m, 0, -0.012 * s, 0), [(0.045 * s, 0.0), (0.052 * s, 0.02 * s), (0.058 * s, 0.034 * s), (0.046 * s, 0.036 * s)], 14)
    lengths = ((0.04, 0.03, 0.025), (0.044, 0.032, 0.026), (0.042, 0.031, 0.025), (0.034, 0.026, 0.021))
    for i, ls in enumerate(lengths):
        u = side * (1.5 - i) * 0.024 * s
        cur = sub(palm, u, 0.048 * s, 0.002 * s)
        for j, (L, bend) in enumerate(zip(ls, (16 + i * 4, 30 + i * 5, 24 + i * 3))):
            cur = sub(cur, rot=(-bend, 0, 0))
            mk.capsule(p, "dark", sub(cur, 0, L * s / 2, 0), 0.0115 * s, L * s + 0.012 * s, 10)
            if j == 0:
                rivet(p, at(cur, 0, 0.002 * s, 0.011 * s), at(cur, 0, 0, 1) - at(cur), 0.004 * s)
            cur = sub(cur, 0, L * s, 0)
    thumb = sub(palm, side * 0.05 * s, -0.02 * s, -0.012 * s, rot=(0, -side * 48, -side * 38))
    mk.capsule(p, "dark", sub(thumb, 0, 0.02 * s, 0), 0.014 * s, 0.05 * s, 10)
    cur = sub(thumb, 0, 0.04 * s, 0)
    for L, bend in ((0.032, 14), (0.026, 22)):
        cur = sub(cur, rot=(-bend, 0, 0))
        mk.capsule(p, "dark", sub(cur, 0, L * s / 2, 0), 0.012 * s, L * s + 0.012 * s, 10)
        cur = sub(cur, 0, L * s, 0)


def left_forearm(p):
    """O antebraço esquerdo: a manga da casaca, o canhão largo de lona com três botões de latão e
    a mão de luva, relaxada ao lado da coxa (a palma para dentro, o polegar à frente)."""
    e, wr = E_L, W_L
    m = frame(e, wr - e, front=(0.25, 0, -1))
    length = (wr - e).length
    for k in (-1, 1):
        mtube(p, "dark", sub(m, k * 0.062, 0, 0, rot=(0, 0, 90)), 0.044, 0.016, 16)
    mbox(p, "dark", sub(m, 0, length * 0.45, 0), (0.07, length * 0.8, 0.07), 0.012)
    lathe(p, "shell", m, [(0.07, 0.03), (0.09, 0.07), (0.098, length * 0.55), (0.092, length * 0.62)], 20)
    cuff_at = length * 0.56
    span = length - cuff_at + 0.01
    cuff = sub(m, 0, cuff_at, 0)
    lathe(p, "trim", cuff, [(0.094, 0.0), (0.118, 0.0), (0.14, span - 0.014), (0.136, span), (0.08, span), (0.094, 0.0)], 24)
    mring(p, "trim", sub(cuff, 0, span - 0.004, 0), 0.138, 0.008, 24, 4)
    for k, v in enumerate((0.22, 0.5, 0.78)):
        q = at(cuff, 0.0, span * v, 0.128 + 0.016 * v)
        mk.dome(p, "metal", frame(q, at(cuff, 0, 0, 1) - at(cuff)), 0.013, 0.008, 12, 3)
    wrist = sub(m, 0, length, 0)
    mtube(p, "dark", sub(wrist, 0, 0.005, 0), 0.04, 0.03, 14)
    hand = sub(wrist, 0, 0.026, 0, rot=(0, -90, 0))
    glove_hand(p, hand, side=1)


def pirate_arms_static(p):
    """A peça "gancho2_arm" (junta Arm): os dois braços de cima com os cotovelos e o braço
    esquerdo com a mão. O antebraço direito (o canhão que se faz âncora) é peça à parte."""
    pirate_upper_arm(p, -1, E_L)
    pirate_upper_arm(p, 1, E_R)
    left_forearm(p)


# ======================================================================================
# O braço-canhão: na ultimate transforma-se, peça a peça, na âncora de um navio de guerra à
# vela (pista "anchor": 0 = canhão, 1 = âncora).
#   1. o arpéu da boca recolhe para dentro da alma, a rodar;
#   2. a culatra abre-se em duas metades que saem para os lados, rodam um quarto de volta e
#      voltam como os dois braços do cepo, com as bolas nas pontas;
#   3. a coroa sai da alma e fecha a boca; as duas patas (as cintas de ferro ao longo da
#      bolada) soltam-se e abrem em V a partir da coroa, e as unhas rodam e abrem em pá;
#   4. o molinete do antebraço roda e a amarra fica pronta: a âncora é lançada (o jogo voa-a).
# Tudo o que forma a âncora é filho do cano ("Gun"): voa inteiro.
# ======================================================================================
# O canhão é curto (a boca a 0,72 m do cotovelo); a âncora é muito maior: a haste estica como
# uma luneta (o cano avança EXT e o tubo de ferro de dentro fica a fazer a ponte), as patas são
# compridas com unhas farpadas e a coroa tem espigões.
_DIR = (GANCHO["muzzle"] - E_R).normalized()
REACH = 0.72
MUZ = E_R + _DIR * REACH
AXIS = _DIR
FR = frame(E_R, AXIS, front=(0, 1, 0))      # u para fora, s ao longo do cano, w para cima
S_TOP, S_BREECH, S_CROWN = 0.24, 0.46, REACH - 0.06
EXT = 0.42                                  # quanto o cano avança na âncora
ARM_LEN = 0.44                              # as patas, da coroa à ponta
PIECES = []


def K(t, off=(0.0, 0.0, 0.0), axis=(1.0, 0.0, 0.0), deg=0.0):
    return (t, off, axis, deg)


def piece(name, parent, pivot, keys, show=None):
    def register(fn):
        PIECES.append({"name": name, "fn": fn, "parent": parent, "pivot": pivot, "keys": keys, "show": show})
        return fn
    return register


def F(u, s_, w, rot=(0, 0, 0)):
    return sub(FR, u, s_, w, rot=rot)


def _f(u, s_, w):
    return at(FR, u, s_, w)


def _spin(t0, t1, turns, axis=(1, 0, 0), steps=16):
    keys = [K(0.0, axis=axis, deg=0.0), K(t0, axis=axis, deg=0.0)]
    for k in range(1, steps + 1):
        keys.append(K(t0 + (t1 - t0) * k / steps, axis=axis, deg=360.0 * turns * k / steps))
    return keys


def spike(p, base, direction, length, radius, role="dark"):
    """Espigão cónico de ferro (coroa, bolas do cepo)."""
    lathe(p, role, frame(Vector(base), Vector(direction)), [(radius, 0.0), (radius * 0.6, length * 0.45), (0.0, length)], 10)


@piece("RForearm", "Arm", (0, 0, 0), [K(0.0)])
def gancho2_rforearm(p):
    """O antebraço que fica: os olhais do cotovelo, a manga vermelha, o canhão de lona com os
    botões, o escovém de latão por onde sai a amarra, o suporte do molinete e a amarra."""
    for k in (-1, 1):
        mtube(p, "dark", F(k * 0.062, 0, 0, rot=(0, 0, 90)), 0.046, 0.016, 16)
        mbox(p, "dark", F(k * 0.062, 0.04, -0.02), (0.016, 0.08, 0.08), 0.005, 1)
    mtube(p, "dark", F(0, 0.1, 0), 0.08, 0.12, 18)
    lathe(p, "shell", FR, [(0.084, 0.03), (0.108, 0.07), (0.118, 0.13), (0.114, 0.15)], 22)
    cuff = F(0, 0.14, 0)
    lathe(p, "trim", cuff, [(0.11, 0.0), (0.13, 0.0), (0.152, 0.07), (0.148, 0.085), (0.096, 0.085), (0.11, 0.0)], 24)
    mring(p, "trim", sub(cuff, 0, 0.081, 0), 0.15, 0.008, 24, 4)
    for v in (0.016, 0.042, 0.068):
        q = at(cuff, 0.128 + 0.026 * v / 0.07, v, 0.0)
        mk.dome(p, "metal", frame(q, at(cuff, 1, 0, 0) - at(cuff)), 0.013, 0.008, 12, 3)
    hawse = F(0, 0.226, 0)
    lathe(p, "metal", hawse, [(0.082, -0.01), (0.098, 0.0), (0.1, 0.008), (0.088, 0.014), (0.078, 0.01)], 22)
    mbox(p, "dark", F(0.13, 0.08, 0.02), (0.03, 0.09, 0.07), 0.008, 1)
    for v in (-0.032, 0.032):
        mbox(p, "dark", F(0.17, 0.08 + v, 0.02), (0.06, 0.012, 0.05), 0.004, 1)
    chain_links(p, _f(0.17, 0.11, -0.03), _f(0.15, 0.17, -0.09), 0.03, 0.0055)
    chain_links(p, _f(0.15, 0.17, -0.09), _f(0.07, 0.205, -0.06), 0.03, 0.0055, phase=1)
    mring(p, "metal", F(0.15, 0.17, -0.09, rot=(0, 0, 90)), 0.016, 0.005, 12, 4)


@piece("RWindlass", "RForearm", (0.17, 0.08, 0.02), _spin(0.08, 0.7, 2.0))
def gancho2_rwindlass(p):
    """O molinete (a coroa de barbotin): roda de gatos onde a amarra engrena, o roquete e o eixo;
    roda ao formar-se a âncora e solta a amarra no lançamento."""
    c = F(0.17, 0.08, 0.02, rot=(0, 0, 90))
    mtube(p, "dark", c, 0.044, 0.05, 18)
    for k in range(8):
        a = k / 8 * math.tau
        mbox(p, "metal", sub(c, math.cos(a) * 0.046, 0, math.sin(a) * 0.046, rot=(0, -math.degrees(a), 0)), (0.012, 0.054, 0.016), 0.002, 1)
    for v in (-0.029, 0.029):
        mtube(p, "metal", sub(c, 0, v, 0), 0.054, 0.008, 22)
    ratchet(p, sub(c, 0, -0.04, 0), 0.042, 12, 0.01)
    mtube(p, "metal", sub(c, 0, 0.0, 0), 0.012, 0.11, 8)


# O cano: avança EXT ao formar-se a âncora (a haste estica).
@piece("Gun", "RForearm", (0, S_BREECH, 0), [K(0.0), K(0.16), K(0.4, (0, EXT, 0))])
def gancho2_gun(p):
    """O cano de bronze, curto (na âncora, a ponta da haste): a culatra interior, os astrágalos,
    a tulipa da boca com a alma escura e o aro aceso; recua ao disparar."""
    prof = [(0.0, S_TOP - 0.01), (0.068, S_TOP), (0.07, S_BREECH), (0.064, S_BREECH + 0.025), (0.056, 0.58), (0.052, REACH - 0.07),
            (0.058, REACH - 0.045), (0.068, REACH - 0.022), (0.072, REACH - 0.008), (0.068, REACH)]
    lathe(p, "metal", FR, prof, 26)
    for v, rr in ((S_BREECH + 0.03, 0.066), (0.56, 0.058), (REACH - 0.06, 0.054)):
        mring(p, "metal", F(0, v, 0), rr, 0.008, 26, 5)
    mtube(p, "dark", F(0, REACH - 0.004, 0), 0.042, 0.01, 18)
    mring(p, "glow", F(0, REACH + 0.001, 0), 0.052, 0.005, 22, 4)
    for w in (-1, 1):
        for v in (0.53, 0.63):
            mbox(p, "dark", F(0, v, w * 0.06), (0.05, 0.016, 0.012), 0.003, 1)


# A haste de ferro que estava dentro do cano: fica para trás quando o cano avança (luneta).
@piece("RShank", "Gun", (0, S_BREECH, 0), [K(0.0), K(0.16), K(0.4, (0, -EXT, 0))], show=[0.12, 2.0])
def gancho2_rshank(p):
    mtube(p, "dark", F(0, (S_TOP + 0.04 + REACH - 0.02) / 2, 0), 0.05, REACH - 0.02 - S_TOP - 0.04, 20, bevel=0.004)
    for v in (S_TOP + 0.08, 0.42, 0.55, REACH - 0.05):
        mring(p, "metal", F(0, v, 0), 0.052, 0.007, 20, 4)
    for v in (0.36, 0.5):
        for k in range(4):
            a = math.radians(45 + 90 * k)
            rivet(p, _f(math.cos(a) * 0.05, v, math.sin(a) * 0.05), _f(math.cos(a), 0, math.sin(a)) - _f(0, 0, 0), 0.006)


# O arpéu da boca: as três unhas viradas para trás à volta da tulipa; recolhe a rodar.
@piece("RGrapple", "Gun", (0, REACH, 0),
       [K(0.0), K(0.03), K(0.18, (0, -0.16, 0), (0, 1, 0), 120.0)], show=[-1.0, 0.19])
def gancho2_rgrapple(p):
    y0 = REACH + 0.05
    rod(p, "metal", _f(0, REACH - 0.1, 0), _f(0, y0 + 0.01, 0), 0.02, 12)
    ball(p, "metal", _f(0, y0 + 0.014, 0), 0.03, 14)
    axis = (_f(0, 1, 0) - _f(0, 0, 0)).normalized()
    rho = 0.06
    for k in range(3):
        t = math.radians(90 + k * 120)
        d = (_f(math.cos(t), 0, math.sin(t)) - _f(0, 0, 0)).normalized()
        centre = _f(0, y0, 0) + d * rho
        arc_tube(p, "metal", frame(centre, axis.cross(d), front=axis), rho, 0.015, -32, 180, 18, 8)
        a = math.radians(-32)
        tip = centre + d * rho * math.cos(a) + axis * rho * math.sin(a)
        back = (d * math.sin(a) - axis * math.cos(a)).normalized()
        lathe(p, "metal", frame(tip, back), [(0.0, -0.006), (0.024, 0.0), (0.0, 0.04)], 12)


# A coroa: sai da alma e fecha a boca, com o anel do arinque e quatro espigões.
@piece("RCrown", "Gun", (0, REACH, 0), [K(0.0, (0, -0.12, 0)), K(0.2, (0, -0.12, 0)), K(0.34)], show=[0.2, 2.0])
def gancho2_rcrown(p):
    c = F(0, REACH, 0)
    lathe(p, "dark", c, [(0.0, -0.06), (0.064, -0.06), (0.084, -0.01), (0.08, 0.035), (0.046, 0.075), (0.0, 0.085)], 22)
    mring(p, "metal", sub(c, 0, -0.014, 0), 0.085, 0.009, 22, 4)
    mring(p, "metal", sub(c, 0, 0.1, 0, rot=(0, 0, 90)), 0.026, 0.007, 14, 4)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        d = (_f(math.cos(a), 0.35, math.sin(a)) - _f(0, 0, 0)).normalized()
        spike(p, _f(math.cos(a) * 0.07, REACH + 0.02, math.sin(a) * 0.07), d, 0.1, 0.026)


# As patas: cintas de ferro deitadas ao longo do cano (por cima e por baixo); soltam-se,
# avançam com o cano e abrem em V a partir da coroa. As unhas são pás farpadas com o fio aceso.
for _w in (1, -1):
    _name = "A" if _w > 0 else "B"

    def _arm(p, w=_w):
        piv = (0, S_CROWN, w * 0.05)
        pts = [_f(0, S_CROWN + 0.02, w * 0.05), _f(0, S_CROWN - 0.12, w * 0.088), _f(0, S_CROWN - 0.26, w * 0.1),
               _f(0, S_CROWN - ARM_LEN, w * 0.094)]
        bar(p, pts, 0.033, "dark", per=8)
        bar(p, [q + (_f(0, 0, w * 0.026) - _f(0, 0, 0)) for q in pts[1:3]], 0.008, "metal", per=6)
        mtube(p, "dark", F(*piv, rot=(0, 0, 90)), 0.036, 0.06, 14)
        mtube(p, "metal", F(*piv, rot=(0, 0, 90)), 0.014, 0.076, 8)
    _arm.__name__ = "gancho2_rarm_" + _name.lower()
    piece("RArm" + _name, "Gun", (0, S_CROWN, _w * 0.05),
          [K(0.0), K(0.36), K(0.44, (0, 0.03, _w * 0.008)), K(0.62, (0, 0.03, _w * 0.008), (1, 0, 0), -_w * 50.0),
           K(0.7, (0, 0.024, _w * 0.006), (1, 0, 0), -_w * 43.0), K(1.0, (0, 0.024, _w * 0.006), (1, 0, 0), -_w * 43.0)])(_arm)

    def _palm(p, w=_w):
        c = F(0, S_CROWN - ARM_LEN + 0.08, w * 0.106)
        blade = [(x * 1.25, y * 1.25) for x, y in ((-0.07, 0.07), (0.07, 0.07), (0.085, 0.0), (0.045, -0.03), (0.06, -0.06),
                                                    (0.0, -0.14), (-0.06, -0.06), (-0.045, -0.03), (-0.085, 0.0))]
        extruded(p, "dark", c, blade, 0.018)
        extruded(p, "metal", sub(c, 0, 0, w * 0.01), [(x * 0.7, y * 0.7 + 0.004) for x, y in blade], 0.004)
        for a, b in zip(blade[3:7], blade[4:7]):
            rod(p, "glow", at(c, a[0], a[1], w * 0.011), at(c, b[0], b[1], w * 0.011), 0.0035, 6)
        rivet(p, at(c, 0, 0.03, w * 0.012), _f(0, 0, w) - _f(0, 0, 0), 0.008)
    _palm.__name__ = "gancho2_rpalm_" + _name.lower()
    # Deitadas sobre o cano (a pá virada para cima e para baixo) e, no fim, rodam um quarto de
    # volta para o plano das patas: a silhueta da âncora, com as farpas à vista.
    piece("RPalm" + _name, "RArm" + _name, (0, S_CROWN - ARM_LEN + 0.08, _w * 0.106),
          [K(0.0), K(0.66), K(0.8, axis=(0, 1, 0), deg=100.0), K(0.86, axis=(0, 1, 0), deg=90.0), K(1.0, axis=(0, 1, 0), deg=90.0)])(_palm)


# A culatra em duas metades: abrem para os lados, rodam um quarto de volta e ficam no topo da
# haste como os dois braços do cepo (atravessados às patas), com as bolas cravejadas nas pontas.
for _k in (1, -1):
    _nm = "O" if _k > 0 else "I"

    def _half(p, k=_k):
        lo = (-90, 90) if k > 0 else (90, 270)
        lathe(p, "metal", FR, [(0.07, S_TOP + 0.005), (0.086, S_TOP + 0.02), (0.088, S_BREECH - 0.03), (0.082, S_BREECH),
                                (0.07, S_BREECH)], 18, arc=lo)
        for v in (S_TOP + 0.05, S_BREECH - 0.05):
            arc_tube(p, "metal", F(0, v, 0), 0.09, 0.008, lo[0], lo[1], 12, 5)
        ballc = _f(k * 0.05, S_TOP - 0.004, 0)
        ball(p, "dark", ballc, 0.034, 14)
        for d in ((k, 0, 0), (k * 0.4, -1, 0), (k * 0.4, 0, 1), (k * 0.4, 0, -1)):
            dd = (_f(*d) - _f(0, 0, 0)).normalized()
            spike(p, ballc + dd * 0.026, dd, 0.04, 0.012)
        # O golfinho (a asa de levantar a peça) no flanco de cada metade.
        bar(p, [_f(k * 0.084, S_TOP + 0.08, 0.03), _f(k * 0.114, S_TOP + 0.11, 0.035), _f(k * 0.116, S_TOP + 0.16, 0.035),
                _f(k * 0.086, S_TOP + 0.18, 0.03)], 0.01, "metal", per=5)
        if k > 0:
            mtube(p, "dark", F(0.03, S_TOP + 0.04, 0.088, rot=(-90, 0, 0)), 0.01, 0.012, 8)
            mbox(p, "metal", F(0.045, S_TOP + 0.04, 0.086), (0.03, 0.03, 0.008), 0.003, 1)
        mbox(p, "dark", F(k * 0.082, S_BREECH - 0.06, 0.0), (0.014, 0.04, 0.02), 0.003, 1)
    _half.__name__ = "gancho2_rbreech_" + _nm.lower()
    piece("RBreech" + _nm, "Gun", (0, S_BREECH, 0),
          [K(0.0), K(0.04), K(0.14, (_k * 0.05, 0.0, 0.0)), K(0.28, (_k * 0.08, -0.05 - EXT * 0.5, 0.0), (0, 0, 1), _k * 60.0),
           K(0.4, (_k * 0.05, -0.16 - EXT, 0.0), (0, 0, 1), _k * 90.0), K(0.46, (_k * 0.045, -0.165 - EXT, 0.0), (0, 0, 1), _k * 90.0)])(_half)


# O arganéu: o anel grande no topo da haste, forrado de cabo como nos navios de guerra; deitado
# dentro da culatra, levanta-se quando ela abre (e fica no topo enquanto o cano avança).
@piece("RRing", "Gun", (0, S_TOP, 0),
       [K(0.0, axis=(0, 1, 0), deg=90.0), K(0.16, axis=(0, 1, 0), deg=90.0), K(0.3, (0, -EXT * 0.5, 0), (0, 1, 0), 60.0),
        K(0.42, (0, -EXT, 0))])
def gancho2_rring(p):
    c = F(0, S_TOP - 0.055, 0, rot=(0, 0, 90))
    mring(p, "dark", c, 0.056, 0.013, 22, 6)
    for k in range(16):
        a = k / 16 * math.tau
        q = at(c, math.cos(a) * 0.056, 0, math.sin(a) * 0.056)
        tang = (at(c, -math.sin(a), 0, math.cos(a)) - at(c)).normalized()
        mring(p, "trim", frame(q, tang), 0.016, 0.0045, 10, 4)
    mtube(p, "dark", F(0, S_TOP - 0.005, 0), 0.028, 0.03, 12)


def write_rig():
    """Os nós, pivôs (espaço do corpo) e chaves (deslocamento e quaternião) de cada peça."""
    from mathutils import Quaternion
    rot = FR.to_3x3()
    nodes = []
    for pc in PIECES:
        keys = []
        for t, off, axis, deg in pc["keys"]:
            q = Quaternion((rot @ Vector(axis)).normalized(), math.radians(deg))
            keys.append([round(t, 4), [round(float(c), 5) for c in rot @ Vector(off)], [round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]])
        node = {"name": pc["name"], "part": pc["fn"].__name__, "parent": pc["parent"], "track": "anchor",
                "pivot": [round(float(c), 5) for c in _f(*pc["pivot"])], "keys": keys}
        if pc["show"]:
            node["show"] = pc["show"]
        nodes.append(node)
    # A âncora: o que voa no lançamento (o cano e tudo o que lhe está pendurado), de onde sai a
    # amarra (o escovém) e onde ela prende (o arganéu).
    RIG["gancho2"] = {"nodes": nodes, "rest": 0.0, "track": "anchor", "barrel_dir": [round(float(c), 5) for c in AXIS],
                      "hawse": [round(float(c), 5) for c in _f(0, 0.226, 0)], "hawse_node": "RForearm",
                      "ring": [round(float(c), 5) for c in _f(0, S_TOP - 0.111, 0)], "ring_node": "RRing",
                      "crown": round(REACH + 0.09 - S_BREECH, 4),
                      # O olho da vigia também é um ecrã: mostra as emoções (com a sobrancelha).
                      "screen_face": True}


# ======================================================================================
def define(part):
    """Regista as peças do GANCHO v3 (substitui as do v2 com os mesmos nomes)."""
    part("gancho2_leg_l")(lambda p: gancho_leg(p, -1))
    part("gancho2_leg_r")(lambda p: gancho_leg(p, 1))
    part("gancho2_torso")(pirate_torso)
    part("gancho2_shoulders")(pirate_shoulders)
    part("gancho2_arm")(pirate_arms_static)
    for pc in PIECES:
        part(pc["fn"].__name__)(pc["fn"])
    write_rig()
    part("gancho3_hull")(pirate_hull)
    part("gancho3x_hull")(lambda q: pirate_hull(q, peak=False, name="gancho3x_hull", negro=True))
    # O GANCHO NEGRO (o corrompido): a perna de pau e os adereços novos.
    import gancho_negro
    gancho_negro.define(part)
