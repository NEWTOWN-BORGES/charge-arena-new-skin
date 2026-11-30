"""GANCHO NEGRO: o GANCHO corrompido, uma cópia do GANCHO v3 com outros adereços.

Importado por gancho_pirate.define. Coordenadas do Godot, no espaço do corpo: Y para cima, frente
em -Z, direita em +X. Tem o mesmo corpo do GANCHO (a pipa, o cabrestante, o baú, os ombros, os
braços, a coxa e o joelho); muda o que se lhe pôs em cima:
- a perna esquerda é de pau: da rótula para baixo, um toco de pau-preto torneado encaixado num
  copo de ferro amarrado com voltas de cabo, com aros de latão, filetes de néon e a ponteira de
  ferro com o rasto de borracha (ganchox_leg_l; a direita, ganchox_leg_r, é a bota do GANCHO);
- um bicórnio de capitão com a copa do chapéu de antes (veste a cúpula da cabeça): as pontas
  dos lados, a parede da frente alta e em arco com a caveira e os ossos cruzados (os olhos da
  caveira acesos), o galão dourado torcido e o filete de néon na borda;
- ombreiras de capitão corrompido por cima do mecanismo do ombro do GANCHO: chapa negra com o
  galão dourado e a fita da equipa, a orla rasgada em dentes com o néon, três espigões, a caveira
  de olhos acesos e correntes penduradas em vez da franja; à direita uma crista, à esquerda o
  poleiro do papagaio (ganchox_shoulders);
- um papagaio-robô no poleiro da ombreira esquerda, com o olho aceso;
- a lanterna acesa à anca;
- na boca do canhão, em vez do arpéu de três unhas, uma ponta de espada afiada (ganchox_rblade,
  trocada no rig pelo "rig_parts" do roster);
- a capa das costas é maior (cinco panos até aos joelhos, numa verga mais larga), negra, rasgada e
  com a caveira em néon (gancho3x_hull, em gancho_pirate).
"""
import math

import bmesh
from mathutils import Matrix, Vector

import mech_kit as mk
from mech_kit import at, axis_frame, frame, lathe, mbox, mring, mtube, plane, rod, sub
from mech_cast import ball
from mech_parts import T
from gancho_pirate import (GH_C, HIP, KNEE_Y, REACH, SHOULDER_Y, F, _catmull, _f, buckle, chain_links, ellipsoid,
                           gancho_leg, leg_knee, leg_thigh, rivet, rope, shoulder_mount, skull_emblem, spike, zone)
from mech_cast import arc_tube, extruded
from mech_kit import sphere_panel


# ======================================================================================
# Auxiliares
# ======================================================================================
def taper_tube(p, role, points, r0, r1, sides=10, per=5, flat=1.0, across=(1, 0, 0)):
    """Tubo afilado ao longo de `points` (curva suave), do raio `r0` ao `r1`. Com `flat` < 1 a
    secção é uma elipse achatada na direção `across` (penas, asas, o bico de lado)."""
    path = _catmull([Vector(q) for q in points], per)
    sides = mk.lod(sides, 6)
    bm = bmesh.new()
    rings = []
    n = len(path)
    for i, q in enumerate(path):
        d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        a_dir = Vector(across) - d * Vector(across).dot(d)
        if a_dir.length < 1e-4:
            a_dir = d.orthogonal()
        a_dir.normalize()
        b_dir = d.cross(a_dir)
        r = r0 + (r1 - r0) * i / (n - 1)
        rings.append([bm.verts.new(q + a_dir * math.cos(t) * r * flat + b_dir * math.sin(t) * r)
                      for t in (math.tau * k / sides for k in range(sides))])
    for r_a, r_b in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((r_a[k], r_a[j], r_b[j], r_b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, Matrix.Identity(4))


# ======================================================================================
# A perna de pau (a esquerda)
# ======================================================================================
def gancho_peg_leg(p, out):
    """A perna de pau, no espaço da perna (pivô da anca na origem, chão em y = -0,64): a anca, a
    coxa e o joelho são os do GANCHO; da rótula para baixo vai tudo com a canela até ao chão (sem
    tornozelo nem pé)."""
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = None
    mech_parts.LAST_TOE = None
    ground = -HIP.y
    with zone(p, "_thigh"):
        leg_thigh(p, out)
    with zone(p, "_shin"):
        leg_knee(p)
        # A garganta: a peça de ferro que segura o copo debaixo do cubo do joelho.
        mbox(p, "dark", T(0, KNEE_Y - 0.045, 0.004), (0.1, 0.05, 0.076), 0.012, 1)
        # O copo do coto: couro sobre ferro, aberto em cima, com os dois aros de latão e as tachas.
        top, bottom = KNEE_Y - 0.06, KNEE_Y - 0.19
        lathe(p, "shell", T(0, 0, 0.004), [(0.046, bottom - 0.014), (0.062, bottom), (0.076, bottom + 0.045),
                                             (0.086, top - 0.035), (0.09, top), (0.078, top + 0.008)], 24)
        for y, r in ((top - 0.006, 0.091), (bottom + 0.012, 0.066)):
            mring(p, "trim", T(0, y, 0.004), r, 0.008, 24, 5)
        for i in range(8):
            a = math.radians(i * 45 + 22.5)
            q = Vector((0.084 * math.cos(a), top - 0.026, 0.004 + 0.084 * math.sin(a)))
            rivet(p, q, (math.cos(a), 0.1, math.sin(a)), 0.006)
        # As voltas de cabo que amarram o copo (falcaça de três voltas, com o chicote preso).
        turns = []
        for k in range(46):
            t = k / 45
            a = math.radians(-90 + t * 3 * 360)
            r = 0.081 - 0.01 * t
            turns.append((r * math.cos(a), top - 0.052 - 0.05 * t, 0.004 + r * math.sin(a)))
        rope(p, turns, 0.0062, per=2)
        # A correia de couro que sobe à coxa, com fivela (por fora).
        buckle(p, plane((out * 0.086, top - 0.1, 0.004), (out, 0, 0), (0, 0, -out)), 0.04, 0.034)
        # O toco: pau-preto torneado (uma conta larga debaixo do copo e um fuste que afina até à
        # ponteira), com um aro de latão, dois filetes de néon e a ponteira de ferro.
        foot = ground + 0.052
        peg = [(0.032, foot - 0.004), (0.035, foot + 0.03), (0.04, -0.555), (0.045, -0.505), (0.05, bottom - 0.068),
               (0.06, bottom - 0.045), (0.063, bottom - 0.032), (0.055, bottom - 0.016), (0.048, bottom - 0.004)]
        lathe(p, "dark", T(0, 0, 0.004), peg, 22)
        mring(p, "trim", T(0, bottom - 0.032, 0.004), 0.063, 0.007, 22, 5)
        for y, r in ((bottom - 0.062, 0.051), (-0.53, 0.043)):
            mring(p, "glow", T(0, y, 0.004), r, 0.0042, 22, 4)
        mtube(p, "metal", T(0, ground + 0.032, 0.004), 0.037, 0.042, 18, bevel=0.004)
        for k in (-1, 1):
            rivet(p, (k * 0.038, ground + 0.038, 0.004), (k, 0, 0), 0.005)
        mtube(p, "rubber", T(0, ground + 0.006, 0.004), 0.035, 0.012, 18)


# ======================================================================================
# O bicórnio de capitão
# ======================================================================================
# O bicórnio veste a cúpula como o chapéu do GANCHO NEGRO de antes (mech_cast.gancho_x_extra): a
# copa é uma cúpula do raio da cabeça (0,25 m) e o referencial fica 9 cm acima do centro dela,
# inclinado 20° (a frente sobe por cima da vigia).
HAT_TILT = 20


def hat_frame():
    return T(0.0, GH_C.y + 0.09, 0.01) @ Matrix.Rotation(math.radians(HAT_TILT), 4, "X")


def hat_crown(p, hf):
    """A copa que encaixa na cabeça, o galão da fita e o filete de néon por cima dele."""
    mk.dome(p, "dark", sub(hf, 0, 0.03, 0), 0.25, 0.2, 28, 7)
    mring(p, "trim", sub(hf, 0, 0.055, 0), 0.252, 0.016, 28, 5)
    mring(p, "glow", sub(hf, 0, 0.08, 0), 0.24, 0.01, 28, 4)


def _smooth(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3.0 - 2.0 * x)


def _angle(a, b):
    return abs((a - b + 180.0) % 360.0 - 180.0)


def _bicorne_brim(phi, u):
    """A aba do bicórnio de capitão: as pontas dos lados, a parede da frente alta e em arco (a da
    caveira) e a de trás mais baixa."""
    t = min(_angle(phi, 0.0), _angle(phi, 180.0)) / 90.0                # 0 nas pontas, 1 à frente e atrás
    reach = 0.28 + (0.35 - 0.28) * (1.0 - t) ** 2.2
    front = _angle(phi, 270.0) < 90.0
    height = 0.085 + (0.135 if front else 0.075) * t ** 1.4
    rho = 0.24 + (reach - 0.24) * _smooth(u / 0.5) + 0.02 * max(u - 0.5, 0.0) / 0.5
    y = 0.012 + height * _smooth((u - 0.22) / 0.78) ** 1.15
    a = math.radians(phi)
    return Vector((rho * math.cos(a), y, rho * math.sin(a)))


def _cocked_brim(p, hf, point):
    """A aba virada com espessura, o galão dourado torcido na borda e o filete de néon por fora."""
    nphi, nu = 120, 11
    bm = bmesh.new()
    grid = [[bm.verts.new(point(360.0 * i / nphi, j / (nu - 1))) for j in range(nu)] for i in range(nphi)]
    for i in range(nphi):
        i2 = (i + 1) % nphi
        for j in range(nu - 1):
            bm.faces.new((grid[i][j], grid[i2][j], grid[i2][j + 1], grid[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.012)
    p.add("dark", bm, hf)
    rope(p, [at(hf, *point(360.0 * i / 90, 1.0)) for i in range(91)], 0.0105, role="trim", per=1, ends=False,
         twist=0.22, lay=0.03)
    neon = []
    for i in range(91):
        phi = 360.0 * i / 90
        out = Vector((math.cos(math.radians(phi)), 0.0, math.sin(math.radians(phi))))
        neon.append(at(hf, *(point(phi, 0.9) + out * 0.009)))
    rope(p, neon, 0.0048, role="glow", sides=6, per=1, ends=False, twist=0.0)


def _face_on(hf, point, phi, u, lift=0.008):
    """Referencial de marcação na aba virada (em `phi`, `u`): virado para fora, com o Z para cima."""
    q, q2 = point(phi, u), point(phi, u + 0.06)
    up = (q2 - q).normalized()
    a = math.radians(phi)
    out = Vector((math.cos(a), 0.0, math.sin(a)))
    normal = (out - up * out.dot(up)).normalized()
    right = Vector((-math.sin(a), 0.0, math.cos(a))) * -1.0
    return hf @ plane(q + normal * lift, normal, right)


def hat_bicorne(p):
    """O bicórnio de capitão: a copa de antes, as pontas dos lados e a caveira na parede da frente."""
    hf = hat_frame()
    hat_crown(p, hf)
    _cocked_brim(p, hf, _bicorne_brim)
    skull_emblem(p, _face_on(hf, _bicorne_brim, 270.0, 0.7), 1.15, bone="label", sockets="glow")


# ======================================================================================
# As ombreiras do GANCHO NEGRO (por cima do mecanismo do GANCHO)
# ======================================================================================
def _tooth(p, role, q, n, along, down, w=0.022, h=0.06, thick=0.012):
    """Um dente da orla rasgada: um triângulo com espessura, deitado na superfície e a apontar
    para baixo."""
    bm = bmesh.new()
    pts = (q - along * w, q + along * w, q + down * h + n * 0.012)
    lo = [bm.verts.new(v - n * thick * 0.5) for v in pts]
    hi = [bm.verts.new(v + n * thick * 0.5) for v in pts]
    bm.faces.new(lo)
    bm.faces.new(list(reversed(hi)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, Matrix.Identity(4))


def pauldron(p, side):
    """A ombreira de capitão corrompido: a placa grande negra e a de baixo, o galão dourado na
    junta, a fita da equipa, a orla rasgada em dentes com o néon, três espigões para fora, a
    caveira de olhos acesos e as correntes penduradas (em vez da franja de latão); à direita uma
    crista, à esquerda o poleiro do papagaio."""
    y = SHOULDER_Y
    c = Vector((side * 0.425, y + 0.02, 0.01))
    m = T(*c)
    a0, a1 = (-90, 90) if side > 0 else (90, 270)
    out_lon = 0.0 if side > 0 else 180.0

    def on(lat, lon, r):
        la, lo = math.radians(lat), math.radians(lon)
        return c + Vector((r * math.cos(la) * math.cos(lo), r * math.sin(la), r * math.cos(la) * math.sin(lo)))

    sphere_panel(p, "dark", m, 0.192, (44, 89), (a0 - 26, a1 + 26), 0.03, (14, 4), gap=0.004)
    sphere_panel(p, "shell", m, 0.184, (13, 46), (a0 - 32, a1 + 32), 0.028, (14, 3), gap=0.004)
    arc_tube(p, "trim", sub(m, 0, 0.192 * math.sin(math.radians(45)), 0), 0.192 * math.cos(math.radians(45)) + 0.004,
             0.009, a0 - 26, a1 + 26, 22, 6)
    arc_tube(p, "team", sub(m, 0, 0.186 * math.sin(math.radians(30)), 0), 0.186 * math.cos(math.radians(30)) + 0.003,
             0.0065, a0 - 32, a1 + 32, 22, 5)
    arc_tube(p, "glow", sub(m, 0, 0.184 * math.sin(math.radians(14)), 0), 0.184 * math.cos(math.radians(14)) + 0.004,
             0.0052, a0 - 32, a1 + 32, 22, 4)
    # A orla rasgada: dentes de chapa a apontar para baixo.
    for k in range(9):
        lon = a0 - 28 + (a1 - a0 + 56) * (k + 0.5) / 9
        q = on(13.5, lon, 0.187)
        n = (q - c).normalized()
        la, lo = math.radians(13.5), math.radians(lon)
        toward_pole = Vector((-math.sin(la) * math.cos(lo), math.cos(la), -math.sin(la) * math.sin(lo)))
        along = Vector((-math.sin(lo), 0.0, math.cos(lo)))
        _tooth(p, "dark", q, n, along, -toward_pole, 0.02, 0.05 + 0.015 * (k % 2))
    # Três espigões para fora, um pouco para cima, cada um num anel.
    for dl in (-34, 0, 34):
        q = on(36, out_lon + dl, 0.19)
        n = (q - c).normalized()
        d = (n + Vector((0, 0.35, 0))).normalized()
        mring(p, "dark", frame(q, n), 0.026, 0.007, 14, 4)
        spike(p, q - d * 0.01, d, 0.105, 0.022, "metal")
    # A caveira na face de fora.
    q = on(23, out_lon, 0.186)
    n = (q - c).normalized()
    skull_emblem(p, plane(q + n * 0.004, n, (0, 0, -side)), 0.85, bone="label", sockets="glow")
    # As correntes penduradas da orla, com um peso na ponta.
    for dl in (-85, -50, 50, 85):
        q = on(12, out_lon + dl, 0.186)
        end = q + Vector((0, -0.078 - 0.012 * (abs(dl) > 60), 0))
        chain_links(p, q, end, 0.022, 0.0042, "metal")
        ball(p, "dark", end + Vector((0, -0.008, 0)), 0.011, 8)
    top = on(89, 0, 0.192)
    if side > 0:
        # A crista: uma barbatana de chapa negra de frente para trás, com o galão por cima.
        fin = [(-0.13, -0.02), (0.13, -0.02), (0.105, 0.03), (0.04, 0.058), (-0.05, 0.052), (-0.115, 0.024)]
        fm = T(top.x, top.y - 0.008, top.z) @ Matrix.Rotation(math.radians(90), 4, "Y")
        extruded(p, "dark", fm, fin, 0.016)
        edge = [at(fm, u, v + 0.004, 0) for u, v in fin[1:]]
        rope(p, edge, 0.0065, role="trim", per=3, ends=False, twist=0.0)
    else:
        # O poleiro do papagaio: uma vara de latão em dois pés, por cima da ombreira.
        for z in (-0.03, 0.12):
            surface = c.y + math.sqrt(max(0.192 ** 2 - (PERCH.x - c.x) ** 2 - (z - c.z) ** 2, 0.0))
            rod(p, "metal", (PERCH.x, surface - 0.012, z), (PERCH.x, PERCH_BAR, z), 0.0075, 8)
        rod(p, "metal", (PERCH.x, PERCH_BAR, -0.075), (PERCH.x, PERCH_BAR, 0.16), 0.011, 10)
        for z in (-0.075, 0.16):
            ball(p, "metal", (PERCH.x, PERCH_BAR, z), 0.016, 10)


def negro_shoulders(p):
    for side in (-1, 1):
        shoulder_mount(p, side)
        pauldron(p, side)


# ======================================================================================
# O papagaio-robô no poleiro da ombreira esquerda
# ======================================================================================
PERCH_BAR = SHOULDER_Y + 0.232                  # a vara do poleiro, 2 cm acima da ombreira
PERCH = Vector((-0.465, PERCH_BAR + 0.016, 0.055))


def parrot(p):
    """Empoleirado na dragona esquerda, virado para a frente e um pouco para fora: o corpo de
    chapa com o peito de latão, a cabeça com a crista, o bico curvo, o olho aceso no aro, as
    asas fechadas com o néon na orla, a cauda comprida e as garras na dragona."""
    pf = T(*PERCH) @ Matrix.Rotation(math.radians(18), 4, "Y") @ Matrix.Scale(1.32, 4)   # a frente roda para fora (-X)
    lean = sub(pf, 0, 0.1, 0.012, rot=(-16, 0, 0))
    ellipsoid(p, "shell", lean, 0.05, 0.078, 0.055)
    ellipsoid(p, "trim", sub(lean, 0, -0.005, -0.04), 0.034, 0.052, 0.018)
    for v in (-0.03, 0.0, 0.03):
        rivet(p, at(lean, 0, v - 0.005, -0.058), at(lean, 0, v, -1.0) - at(lean, 0, v, 0), 0.0045)
    head = at(pf, 0, 0.192, -0.026)
    ball(p, "shell", head, 0.047 * 1.32, 14)
    # A crista: três penas curtas de chapa escura para trás.
    for k, (dy, dz) in enumerate(((0.04, -0.005), (0.036, 0.02), (0.024, 0.04))):
        base = head + (at(pf, 0, dy, dz) - at(pf, 0, 0, 0)) * 0.95
        tip = base + (at(pf, 0, 0.05 - k * 0.01, 0.045 + k * 0.01) - at(pf, 0, 0, 0))
        mid = base.lerp(tip, 0.5) + (at(pf, 0, 0.012, 0) - at(pf, 0, 0, 0))
        taper_tube(p, "dark", [base, mid, tip], 0.016 * 1.32, 0.003, sides=8, per=3)
    # O olho aceso num aro de latão, de cada lado da cabeça.
    for s in (-1, 1):
        eye = head + (at(pf, s * 0.036, 0.008, -0.012) - at(pf, 0, 0, 0))
        side = (at(pf, s, 0, 0) - at(pf, 0, 0, 0)).normalized()
        ball(p, "glow", eye, 0.0105 * 1.32, 10)
        mring(p, "metal", frame(eye, side), 0.0135 * 1.32, 0.004, 12, 4)
    # O bico curvo de latão (a maxila por cima, em gancho, e a mandíbula por baixo).
    beak = [head + (at(pf, 0, dy, dz) - at(pf, 0, 0, 0)) for dy, dz in
            ((0.01, -0.036), (0.012, -0.07), (-0.008, -0.096), (-0.04, -0.098), (-0.062, -0.082))]
    taper_tube(p, "metal", beak, 0.027 * 1.32, 0.004, sides=12, per=4, flat=0.72, across=(1, 0, 0))
    jaw = [head + (at(pf, 0, dy, dz) - at(pf, 0, 0, 0)) for dy, dz in ((-0.02, -0.034), (-0.032, -0.056), (-0.038, -0.066))]
    taper_tube(p, "dark", jaw, 0.016 * 1.32, 0.004, sides=8, per=3)
    # As asas fechadas ao longo do corpo, com o néon na orla de baixo.
    for s in (-1, 1):
        wing = [at(pf, s * 0.05, 0.155, -0.005), at(pf, s * 0.056, 0.1, 0.03), at(pf, s * 0.045, 0.035, 0.075),
                at(pf, s * 0.03, -0.01, 0.1)]
        across = (at(pf, s, 0, 0) - at(pf, 0, 0, 0)).normalized()
        taper_tube(p, "dark", wing, 0.042 * 1.32, 0.012, sides=12, per=4, flat=0.3, across=across)
        # As penas de cobertura (douradas) no ombro da asa, e o néon ao longo da orla.
        cover = [at(pf, s * 0.056, 0.15, -0.008), at(pf, s * 0.06, 0.112, 0.016), at(pf, s * 0.055, 0.075, 0.04)]
        taper_tube(p, "trim", cover, 0.03 * 1.32, 0.012, sides=10, per=4, flat=0.32, across=across)
        edge = [w + across * 0.008 + (at(pf, 0, -0.035, 0.012) - at(pf, 0, 0, 0)) for w in wing[:3]]
        taper_tube(p, "glow", edge, 0.0055, 0.0035, sides=6, per=4)
    # A cauda comprida: três penas a cair por trás da dragona.
    for k, (dx, role) in enumerate(((-0.016, "dark"), (0.0, "trim"), (0.016, "dark"))):
        tail = [at(pf, dx * 0.6, 0.04, 0.05), at(pf, dx, -0.04, 0.1), at(pf, dx * 1.5, -0.15 - 0.015 * (k % 2), 0.13),
                at(pf, dx * 1.9, -0.23 - 0.02 * (k % 2), 0.13)]
        taper_tube(p, role, tail, 0.019 * 1.32, 0.007, sides=8, per=4, flat=0.3, across=(at(pf, 0, 0, 1) - at(pf, 0, 0, 0)).normalized())
    # As patas e as garras: dois dedos à frente e dois atrás em cada pata, agarrados à dragona.
    for s in (-1, 1):
        hip_p = at(pf, s * 0.022, 0.045, 0.0)
        ankle = at(pf, s * 0.022, 0.012, -0.004)
        rod(p, "metal", hip_p, ankle, 0.0065, 8)
        for dx, dz in ((-0.008, -0.03), (0.008, -0.03), (-0.004, 0.026), (0.006, 0.024)):
            claw = at(pf, s * 0.022 + dx, -0.004, dz)
            taper_tube(p, "metal", [ankle, claw], 0.005, 0.0025, sides=6, per=2)


# ======================================================================================
# A ponta de espada na boca do canhão (no lugar do arpéu do GANCHO)
# ======================================================================================
def ganchox_rblade(p):
    """A ponta de espada afiada que sai da boca do canhão, como uma baioneta: lâmina negra de
    secção em losango, os gumes e o sulco com filete de néon, o encaixe de latão na tulipa com as
    guardas, e o espigão dentro da alma. Vai no nó do arpéu (RGrapple): recolhe a rodar e
    esconde-se quando o braço se faz âncora. No espaço do braço (FR: s ao longo do cano)."""
    base, tip = REACH + 0.018, REACH + 0.36
    # O espigão dentro da alma e o encaixe de latão na boca, com as duas guardas (para cima e
    # para baixo) e as bolas nas pontas.
    rod(p, "dark", _f(0, REACH - 0.1, 0), _f(0, base, 0), 0.02, 12)
    mtube(p, "metal", F(0, REACH + 0.008, 0), 0.05, 0.022, 20, bevel=0.003)
    mring(p, "glow", F(0, REACH + 0.02, 0), 0.044, 0.004, 20, 4)
    for w in (-1, 1):
        rod(p, "metal", _f(0, base + 0.004, 0), _f(0, base + 0.016, w * 0.086), 0.0095, 10)
        ball(p, "metal", _f(0, base + 0.018, w * 0.09), 0.014, 10)
    # A lâmina: estações ao longo do cano; a meia-largura (w) e a meia-espessura (u) afinam até
    # à ponta, mais depressa no último terço (a ponta afiada).
    stations = []
    for i in range(15):
        k = i / 14
        s_ = base + (tip - base) * k
        hw = 0.034 * (1.0 - 0.18 * k) if k < 0.62 else 0.034 * 0.89 * (1.0 - (k - 0.62) / 0.38) ** 0.85
        ht = 0.0105 * (1.0 - 0.55 * k)
        stations.append((s_, max(hw, 0.0008), max(ht, 0.0008)))
    bm = bmesh.new()
    rings = [[bm.verts.new(_f(0, s_, hw)), bm.verts.new(_f(ht, s_, 0)), bm.verts.new(_f(0, s_, -hw)),
              bm.verts.new(_f(-ht, s_, 0))] for s_, hw, ht in stations]
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((r0[k], r0[j], r1[j], r1[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add("dark", bm, Matrix.Identity(4))
    # Os gumes acesos (de cima e de baixo) e o sulco aceso nas duas faces (até meio da lâmina).
    for w in (-1, 1):
        edge = [_f(0, s_, w * (hw + 0.0015)) for s_, hw, _ in stations[:-1]]
        taper_tube(p, "glow", edge, 0.0034, 0.0016, sides=6, per=2)
    for u in (-1, 1):
        fuller = [_f(u * (ht + 0.0008), s_, 0) for s_, _, ht in stations[1:9]]
        taper_tube(p, "glow", fuller, 0.0028, 0.0018, sides=6, per=2)


# ======================================================================================
# O extra do GANCHO NEGRO: o bicórnio, o papagaio e a lanterna da anca
# ======================================================================================
def hip_lantern(p):
    """A lanterna acesa à anca, pendurada de um gancho (como no GANCHO NEGRO de antes)."""
    hook = Vector((-0.34, 0.86, 0.02))
    rod(p, "metal", hook, hook + Vector((-0.02, -0.08, 0.0)), 0.007, 6)
    lamp = T(*(hook + Vector((-0.02, -0.14, 0.0))))
    mtube(p, "glow", lamp, 0.04, 0.09, 12)
    lathe(p, "dark", sub(lamp, 0, 0.045, 0), [(0.05, 0.0), (0.0, 0.04)], 12)
    mring(p, "dark", sub(lamp, 0, -0.045, 0), 0.045, 0.009, 12, 4)
    for k in range(4):
        a = math.radians(k * 90 + 45)
        rod(p, "dark", at(lamp, math.cos(a) * 0.042, -0.045, math.sin(a) * 0.042),
            at(lamp, math.cos(a) * 0.042, 0.045, math.sin(a) * 0.042), 0.005, 4)


def negro_extra(p):
    hat_bicorne(p)
    parrot(p)
    hip_lantern(p)


def define(part):
    """Regista as peças do GANCHO NEGRO (o extra substitui o do GANCHO NEGRO de antes)."""
    part("ganchox_leg_l")(lambda q: gancho_peg_leg(q, -1))
    part("ganchox_leg_r")(lambda q: gancho_leg(q, 1))
    part("ganchox_shoulders")(negro_shoulders)
    part("ganchox_rblade")(ganchox_rblade)
    part("gancho_x_extra")(negro_extra)
