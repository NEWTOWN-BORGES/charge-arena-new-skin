"""HÉLIO v4: o cavaleiro do sol, guerreiro de armadura robótica e líder da equipa Raio Solar.

Importado por mech_kit.define_parts (que lhe passa `part`), depois do mech_cast. Coordenadas do
Godot, no espaço do corpo: Y para cima, frente em -Z, direita em +X.

É alto e esguio: pernas compridas, cintura fina, tronco em V e a cabeça pequena para o corpo,
assente num gorjal baixo (o pescoço quase não se vê). A mecânica é a de uma armadura de placas feita máquina (nada de servos à vista como no
BIT, nada de cordas como no GANCHO, nada de molas de tanque como no SALVO):
- por baixo, um esqueleto escuro de veios e rótulas; por cima, placas de marfim debruadas a ouro
  que se sobrepõem em lâminas (gorjal, ombros, cintura, coxas e pés), como numa armadura a sério;
- cada junta tem a sua proteção (cotoveleiras e joelheiras com leque) e, no eixo, um anel solar
  aceso: a luz do reator chega a todas;
- os músculos são pistões de ouro e os nervos são riscos de néon;
- no peito, uma couraça facetada com a quilha ao meio e o medalhão do sol da equipa Raio Solar;
  atrás do elmo, um disco de sol fixo.

Armas: a mão direita transforma-se na espada longa, a Espada Solar (rig "helio7", pista
"deploy"), como a mão do BIT no canhão: calmo, o antebraço desce e a mão sai pelo sol da boca do
braçal; a lutar, o antebraço levanta-se, a mão fecha-se e dobra-se para baixo do braçal, a lâmina
sai de dentro dele pelo sol em três troços que se encaixam e os raios da guarda abrem. O braço
esquerdo traz o escudo com o sol, preso ao antebraço, e a manopla livre. Às
costas, as asas de penas de latão do HÉLIO de sempre (helio_wings, como mech_cast.helio6_wings),
nos encaixes da couraça.

O HÉLIO POENTE (no fim do ficheiro) troca a espada pela Lança do Poente, que sai do braçal pelo
punho de ouro (rig "helio7x").
"""
import math

import bmesh
from mathutils import Matrix, Vector

import mech_kit as mk
from mech_kit import at, axis_frame, cyl_panel, frame, hinge, lathe, mbox, mring, mtube, piston, rod, sphere_panel, sub
from mech_cast import ball, extruded, feather, lerp2, raio_solar, scaled, wing_plane
from mech_parts import T, shoulder
from bit_arms import gear, real_hand
from gancho_pirate import zone

HIP = Vector((0.18, 0.9, 0.0))
GROUND = -HIP.y               # o chão, no espaço da perna
KNEE_Y = -0.41                # joelho, no espaço da perna (anca na origem)
ANKLE_Y = -0.77               # tornozelo: 0,13 m acima do chão
TOE_Y = GROUND + 0.024        # a charneira da biqueira, rente à sola…
TOE_Z = -0.13                 # …à frente do peito do pé

SHOULDER_Y = 1.52
PIN_X = 0.4155                # o pino do ombro (mech_parts.shoulder com o suporte a 0,3)
WING_Y = 1.56                 # a altura das charneiras das asas, nas costas
HEAD_C = Vector((0.0, 1.84, 0.0))
ELBOW_L = Vector((-0.47, 1.12, 0.02))
WRIST_L = Vector((-0.5, 0.85, -0.06))
ELBOW_R = Vector((0.47, 1.12, -0.03))
MUZZLE = Vector((0.42, 0.98, -1.6))   # a ponta da espada longa (e da lança do POENTE): a boca do tiro
SLIT = (0.15, 0.075)          # a viseira do elmo, onde se veem os olhos (o ecrã)
# Um elipsoide de raio 1 (perfil para o lathe num referencial esticado).
SPHERE = [(0.0, -1.0)] + [(math.sin(math.radians(a)), -math.cos(math.radians(a))) for a in range(15, 180, 15)] + [(0.0, 1.0)]


# ======================================================================================
# Ferramentas da armadura
# ======================================================================================
def ellip(p, role, c, radii, lat, lon, t=0.024, steps=(14, 6), gap=0.0):
    """Painel de um elipsoide de semi-eixos `radii` à volta de `c` (sphere_panel esticado)."""
    k = sum(radii) / 3
    sphere_panel(p, role, scaled(c, *radii), 1.0, lat, lon, t / k, steps, gap / k)


def ellip_patch(p, role, c, radii, lon, lat_lo, lat_hi, t=0.022, steps=(16, 4), lift=0.0):
    """Painel de um elipsoide com as bordas à medida: entre as latitudes lat_lo(lon) e lat_hi(lon)
    (graus), para lon em `lon` (graus, -90 = frente): chapas com bordas em V ou em bico. `lift`
    afasta-o da superfície."""
    rx, ry, rz = radii
    r = (rx + ry + rz) / 3

    def point(u, v, depth):
        lo, hi = lat_lo(math.degrees(u)), lat_hi(math.degrees(u))
        la = math.radians(lo + (hi - lo) * v)
        k = 1.0 + (lift - depth) / r
        return Vector(c) + Vector((rx * k * math.cos(la) * math.cos(u), ry * k * math.sin(la), rz * k * math.cos(la) * math.sin(u)))
    mk._shell_panel(p, role, Matrix.Identity(4), point, (math.radians(lon[0]), math.radians(lon[1])), (0.0, 1.0), t, steps)


def slab(p, role, corners, thickness):
    """Chapa com os quatro cantos dados (quase num plano) e a espessura ao longo da normal."""
    a, b, c, d = (Vector(q) for q in corners)
    n = (c - a).cross(d - b).normalized() * (thickness / 2)
    bm = bmesh.new()
    front = [bm.verts.new(q - n) for q in (a, b, c, d)]
    back = [bm.verts.new(q + n) for q in (a, b, c, d)]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.add(role, bm, Matrix.Identity(4))


def sun_bolt(p, m, r=0.04):
    """O eixo de uma junta, à vista: disco de ouro com o anel solar aceso e o centro escuro
    (`m` com o Y local a sair da junta)."""
    mtube(p, "metal", m, r, 0.016, 18, bevel=0.003)
    mring(p, "glow", sub(m, 0, 0.009, 0), r * 0.68, r * 0.13, 18, 4)
    mtube(p, "dark", sub(m, 0, 0.01, 0), r * 0.3, 0.006, 10)


def band(p, role, m, r_bottom, r_top, height, thickness=0.012, detail=28):
    """Lâmina cónica à volta do Y local de `m` (de gorjal, de cintura ou de braço)."""
    lathe(p, role, m, [(r_bottom - thickness, 0.0), (r_bottom, 0.0), (r_top, height), (r_top - thickness, height),
                       (r_bottom - thickness, 0.0)], detail)


def fan(p, role, m, size=1.0, thickness=0.018):
    """O leque de uma cotoveleira ou joelheira, no plano XY local de `m` (X para a frente), com o
    bico para trás."""
    pts = [(0.07, 0.0), (0.05, 0.06), (0.0, 0.08), (-0.06, 0.05), (-0.11, 0.0), (-0.06, -0.05), (0.0, -0.08), (0.05, -0.06)]
    extruded(p, role, m, [(u * size, v * size) for u, v in pts], thickness)


def crest(p, c, ry, rz, a0, a1, height, x=0.0, thick=0.026, n=12, role="trim", neon=True):
    """Crista num arco de elipse do plano YZ à volta de `c` (0 graus = frente, 90 = topo), que sobe
    `height(t)` acima do arco; com `neon`, um risco aceso a meia altura, visto dos dois lados."""
    def point(a, h):
        a = math.radians(a)
        y, z = ry * math.sin(a), -rz * math.cos(a)
        k = math.hypot(y / ry, z / rz)
        ny, nz = (y / ry ** 2), (z / rz ** 2)
        ln = math.hypot(ny, nz)
        return Vector((x, c.y + y / k + ny / ln * h, c.z + z / k + nz / ln * h))
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        a_0, a_1 = a0 + (a1 - a0) * t0, a0 + (a1 - a0) * t1
        h0, h1 = height(t0), height(t1)
        slab(p, role, [point(a_0, -0.012), point(a_1, -0.012), point(a_1, h1), point(a_0, h0)], thick)
        if neon:
            slab(p, "glow", [point(a_0, h0 * 0.42), point(a_1, h1 * 0.42), point(a_1, h1 * 0.6), point(a_0, h0 * 0.6)], thick + 0.006)


# ======================================================================================
# O elmo: cúpula com o sobrolho em V, viseira, faces em bico e o pente
# ======================================================================================
HR = (0.14, 0.16, 0.15)       # os semi-eixos do elmo


def brow(lon):
    """A borda de baixo da testa: desce em V ao meio da cara (o sobrolho do herói)."""
    return 18.0 - 12.0 * max(0.0, 1.0 - abs(lon + 90.0) / 50.0)


def cheek_top(lon):
    """A borda de cima das faces: a viseira fica aberta à frente e fecha-se dos lados."""
    return -14.0 + 32.0 * min(1.0, max(0.0, (abs(lon + 90.0) - 45.0) / 30.0))


def chin(lon):
    """A borda de baixo das faces: desce em bico até ao queixo."""
    return -40.0 - 26.0 * max(0.0, 1.0 - abs(lon + 90.0) / 60.0)


def helio_helm(p):
    """O elmo do cavaleiro do sol: a cúpula com o sobrolho em V debruado a ouro, a viseira por
    baixo (com os olhos), as faces a descer em bico até ao queixo, o pente de ouro com néon da
    testa à nuca, os eixos solares dos lados e a nuca em lâmina com a faixa de equipa."""
    c = HEAD_C
    rx, ry, rz = HR
    mk.HEADS["helio7_head"] = {"top": round(c.y + ry + 0.08, 3), "center": round(c.y, 3), "aspect": round(SLIT[0] / SLIT[1], 3)}
    lathe(p, "dark", scaled((c.x, c.y, c.z + 0.012), rx - 0.02, ry - 0.02, rz - 0.045), SPHERE, 22)
    p.screen((c.x, c.y - 0.004, c.z - 0.115), SLIT, bulge=0.006)
    ellip_patch(p, "shell", c, HR, (-180, 180), brow, lambda lon: 90.0, 0.022, (32, 6))
    ellip_patch(p, "trim", c, HR, (-172, -8), lambda lon: brow(lon) - 1.0, lambda lon: brow(lon) + 5.0, 0.016, (28, 1), lift=0.006)
    ellip_patch(p, "shell", c, HR, (-178, -2), chin, cheek_top, 0.022, (28, 5))
    ellip_patch(p, "trim", c, HR, (-176, -4), lambda lon: chin(lon) - 1.0, lambda lon: chin(lon) + 5.0, 0.016, (28, 1), lift=0.006)
    ellip_patch(p, "trim", c, HR, (-136, -44), lambda lon: cheek_top(lon) - 4.0, lambda lon: cheek_top(lon) + 1.0, 0.014, (16, 1), lift=0.005)
    big = tuple(r + 0.008 for r in HR)
    ellip_patch(p, "shell", c, big, (0, 180), lambda lon: -52.0, lambda lon: 20.0, 0.02, (16, 4))
    ellip_patch(p, "trim", c, tuple(r + 0.012 for r in HR), (2, 178), lambda lon: -55.0, lambda lon: -49.0, 0.016, (16, 1))
    mbox(p, "team", T(c.x, c.y - 0.05, c.z + rz + 0.012), (0.1, 0.022, 0.008), 0.004, 1)
    for side in (-1, 1):
        sun_bolt(p, axis_frame((side * (rx + 0.006), c.y - 0.012, c.z + 0.005), "x" if side > 0 else "-x"), 0.042)
    crest(p, c, ry, rz, 22, 162, lambda t: 0.018 + 0.062 * math.sin(math.pi * t) ** 0.6, thick=0.026)


# ======================================================================================
# O tronco: couraça facetada em V com a quilha e o medalhão do sol, cintura fina, pescoço alto
# em anéis, encaixes das asas e o disco de sol num mastro, atrás do elmo
# ======================================================================================
# Os cantos da couraça do lado direito (o esquerdo é o espelho): a frente desce em quilha até ao
# medalhão e fecha-se em V por baixo, sobre a cintura.
F_TOP_C, F_TOP_S = Vector((0.0, 1.6, -0.15)), Vector((0.25, 1.6, -0.08))
F_MID_C, F_MID_S = Vector((0.0, 1.44, -0.2)), Vector((0.27, 1.46, -0.07))
F_LOW_C, F_LOW_S = Vector((0.0, 1.25, -0.16)), Vector((0.16, 1.3, -0.1))
B_TOP_C, B_TOP_S = Vector((0.0, 1.6, 0.13)), Vector((0.25, 1.6, 0.09))
B_MID_C, B_MID_S = Vector((0.0, 1.44, 0.16)), Vector((0.27, 1.46, 0.09))
B_LOW_C, B_LOW_S = Vector((0.0, 1.27, 0.13)), Vector((0.16, 1.3, 0.1))


def mx(q, side):
    return Vector((q.x * side, q.y, q.z))


def edge(p, role, pts, r, nudge=(0.0, 0.0, 0.0)):
    """Um debrum (ou um risco de néon) de tubo pelos pontos dados, com bolas nas esquinas."""
    pts = [Vector(q) + Vector(nudge) for q in pts]
    for a, b in zip(pts, pts[1:]):
        rod(p, role, a, b, r, 8)
    for q in pts:
        ball(p, role, q, r, 8)


def helio_torso(p, poente=False):
    """O tronco do HÉLIO; com `poente` (o HÉLIO POENTE), sem o disco de sol de marfim atrás do
    elmo: o sol poente vem no helio7x_extra."""
    # O interior escuro, por dentro da couraça.
    lathe(p, "dark", scaled((0.0, 1.43, -0.005), 1.0, 1.0, 0.62),
          [(0.0, -0.17), (0.13, -0.17), (0.22, -0.02), (0.22, 0.1), (0.13, 0.17), (0.0, 0.17)], 24)
    for side in (-1, 1):
        f = [mx(q, side) for q in (F_TOP_C, F_TOP_S, F_MID_S, F_MID_C, F_LOW_S, F_LOW_C)]
        b = [mx(q, side) for q in (B_TOP_C, B_TOP_S, B_MID_S, B_MID_C, B_LOW_S, B_LOW_C)]
        slab(p, "shell", [f[0], f[1], f[2], f[3]], 0.022)
        slab(p, "shell", [f[3], f[2], f[4], f[5]], 0.022)
        slab(p, "shell", [f[1], b[1], b[2], f[2]], 0.02)
        slab(p, "shell", [f[2], b[2], b[4], f[4]], 0.02)
        slab(p, "shell", [b[0], b[1], b[2], b[3]], 0.02)
        slab(p, "shell", [b[3], b[2], b[4], b[5]], 0.02)
        # Debruns de ouro: o cimo, os lados e a borda de baixo em V, com néon por baixo dela.
        edge(p, "trim", [f[0], f[1]], 0.012, (0, 0.004, -0.01))
        edge(p, "trim", [f[1], f[2], f[4]], 0.012, (side * 0.008, 0, -0.008))
        edge(p, "trim", [f[4], f[5]], 0.012, (0, 0, -0.012))
        edge(p, "glow", [f[4], f[5]], 0.007, (0, -0.014, -0.014))
        edge(p, "trim", [b[4], b[5]], 0.011, (0, 0, 0.01))
    # A quilha de ouro ao meio e o medalhão do sol aceso, numa base escura.
    edge(p, "trim", [F_TOP_C, F_MID_C, F_LOW_C], 0.015, (0, 0, -0.012))
    mtube(p, "dark", axis_frame((0.0, 1.445, -0.17), "-z"), 0.1, 0.08, 28, bevel=0.006)
    mring(p, "trim", axis_frame((0.0, 1.445, -0.212), "z"), 0.1, 0.01, 28, 5)
    raio_solar(p, T(0.0, 1.445, -0.214), 0.1, core=True, badge=True)
    # O cimo: o colar que fecha a couraça à volta do pescoço.
    yoke = scaled((0.0, 1.6, 0.0), 1.0, 1.0, 0.62)
    lathe(p, "shell", yoke, [(0.25, 0.0), (0.28, 0.0), (0.12, 0.06), (0.09, 0.06), (0.25, 0.0)], 36)
    lathe(p, "trim", yoke, [(0.27, -0.01), (0.288, -0.01), (0.288, 0.006), (0.27, 0.006), (0.27, -0.01)], 36)
    # O pescoço quase não se vê: uma coluna curta, escondida no gorjal baixo e largo onde o elmo
    # assenta (o queixo fica por dentro dele, como numa armadura).
    mtube(p, "dark", T(0, 1.69, 0.0), 0.05, 0.12, 14)
    band(p, "shell", T(0, 1.655, 0.0), 0.11, 0.1, 0.045, 0.016)
    band(p, "trim", T(0, 1.694, 0.0), 0.102, 0.1, 0.012, 0.014)
    # O mecanismo das asas: a caixa de engrenagens entre as charneiras, com duas rodas à vista e o
    # sol aceso no veio do meio, e um pistão de ouro que levanta o osso de cada asa.
    box = T(0.0, WING_Y - 0.02, 0.17)
    mbox(p, "dark", box, (0.34, 0.2, 0.09), 0.02)
    mbox(p, "trim", sub(box, 0, 0, 0.047), (0.3, 0.16, 0.008), 0.004, 1)
    for side in (-1, 1):
        gear(p, axis_frame((side * 0.05, WING_Y - 0.02, 0.224), "z"), 0.04, 12, 0.014)
        to3, _ = wing_plane(side, Vector((side * 0.12, WING_Y, 0.2)))
        piston(p, (side * 0.16, WING_Y - 0.1, 0.2), to3((0.1, 0.13)), 0.012)
    sun_bolt(p, axis_frame((0.0, WING_Y + 0.05, 0.218), "z"), 0.026)
    # O disco de sol atrás do elmo, num mastro que sai de cima da caixa (para lá das asas).
    if not poente:
        rod(p, "trim", (0, WING_Y + 0.07, 0.19), (0, HEAD_C.y - 0.19, 0.43), 0.022, 10)
        raio_solar(p, T(0.0, HEAD_C.y, 0.42), 0.38)
    # O abdómen: três lâminas que se encaixam, debruadas a ouro.
    for k in range(3):
        yb = 1.235 - 0.055 * k
        m = scaled((0.0, yb, 0.0), 1.0, 1.0, 0.8)
        band(p, "shell", m, 0.158 - 0.006 * k, 0.17 - 0.006 * k, 0.07, 0.016)
        band(p, "trim", scaled((0.0, yb - 0.004, 0.0), 1.0, 1.0, 0.8), 0.162 - 0.006 * k, 0.162 - 0.006 * k, 0.012, 0.012)
    # A cintura: o veio largo e escuro, com o anel solar aceso entre dois anéis de ouro.
    lathe(p, "dark", scaled((0.0, 1.07, 0.0), 1.0, 1.0, 0.85), [(0.0, -0.06), (0.128, -0.06), (0.128, 0.06), (0.0, 0.06)], 28)
    for y in (1.035, 1.105):
        mring(p, "trim", scaled((0.0, y, 0.0), 1.0, 1.0, 0.85), 0.136, 0.013, 28, 5)
    mring(p, "glow", scaled((0.0, 1.07, 0.0), 1.0, 1.0, 0.85), 0.131, 0.008, 28, 4)
    # O cinto com a fivela do sol, a bacia e as abas da frente e de trás.
    band(p, "trim", scaled((0.0, 0.982, 0.0), 1.0, 1.0, 0.8), 0.164, 0.164, 0.036, 0.02)
    raio_solar(p, T(0.0, 1.0, -0.135), 0.045, core=True, badge=True)
    for i in range(12):
        a = math.radians(-90 + 30 * i)
        if i == 0:
            continue
        ball(p, "metal", (0.167 * math.cos(a), 1.0, 0.8 * 0.167 * math.sin(a)), 0.009, 8)
    mbox(p, "dark", T(0, 0.93, 0.0), (0.3, 0.12, 0.2), 0.03)
    for side in (-1, 1):
        mring(p, "dark", axis_frame((side * 0.13, HIP.y, 0.0), "x"), 0.055, 0.013, 18, 4)
    # As abas: duas lâminas à frente e duas atrás, debruadas a ouro.
    for zs in (-1, 1):
        for (y0, y1, w0, w1, z0, z1) in ((0.98, 0.875, 0.07, 0.06, 0.118, 0.134), (0.89, 0.79, 0.06, 0.05, 0.132, 0.148)):
            slab(p, "shell", [(-w0, y0, zs * z0), (w0, y0, zs * z0), (w1, y1, zs * z1), (-w1, y1, zs * z1)], 0.016)
            slab(p, "trim", [(-w1 - 0.002, y1 + 0.016, zs * (z1 + 0.002)), (w1 + 0.002, y1 + 0.016, zs * (z1 + 0.002)),
                             (w1 + 0.002, y1, zs * (z1 + 0.004)), (-w1 - 0.002, y1, zs * (z1 + 0.004))], 0.02)


def helio_wings(p):
    """As asas de penas de latão do HÉLIO de sempre (mech_cast.helio6_wings), mais acima, nas
    costas do cavaleiro alto: o osso de latão com a charneira e o pulso, as primárias douradas em
    leque, as secundárias creme, as coberturas e a pena-sol acesa na ponta do osso."""
    for side in (-1, 1):
        root = Vector((side * 0.12, WING_Y, 0.2))
        to3, basis = wing_plane(side, root)
        elbow, wrist = (0.24, 0.32), (0.5, 0.46)
        mtube(p, "metal", axis_frame(root, "z"), 0.035, 0.07, 14)
        rod(p, "metal", to3((0, 0)), to3(elbow), 0.026, 12)
        rod(p, "metal", to3(elbow), to3(wrist), 0.022, 12)
        for q in (elbow, wrist):
            ball(p, "trim", to3(q), 0.034)
        for i, (ang, ln) in enumerate(((-4, 0.46), (-22, 0.52), (-40, 0.52), (-56, 0.5), (-70, 0.47))):
            feather(p, "trim", basis, lerp2(wrist, elbow, i * 0.05), ang, ln, 0.1)
        for i in range(5):
            t = 0.28 + i * 0.18
            base = lerp2(wrist, elbow, t) if t <= 1 else lerp2(elbow, (0.0, 0.0), t - 1)
            feather(p, "shell", basis, base, -80 - i * 4, 0.46 - i * 0.04, 0.1, lift=0.006)
        for i in range(7):
            t = i / 6
            base = lerp2((0.04, 0.04), elbow, t * 1.0) if t < 0.5 else lerp2(elbow, wrist, (t - 0.5) * 2)
            for lift in (-0.014, 0.014):
                feather(p, "metal", basis, (base[0], base[1] + 0.02), -80 + t * 30, 0.17, 0.085, lift=lift, thickness=0.012)
        mtube(p, "glow", frame(to3(wrist, 0.0), basis.to_3x3() @ Vector((0, 0, 1))), 0.018, 0.05, 12)


# ======================================================================================
# Os ombros: juntas, ombreiras em três lâminas com o sol, a guarda do pescoço
# ======================================================================================
def pauldron(p, side, drum):
    c = Vector((drum.x + side * 0.02, SHOULDER_Y + 0.03, 0.01))
    lon = (-105, 105) if side > 0 else (75, 285)
    for lat, r in (((36, 88), 0.165), ((10, 40), 0.16), ((-18, 14), 0.155)):
        sphere_panel(p, "shell", T(*c), r, lat, lon, 0.022, (16, 5))
        sphere_panel(p, "trim", T(*c), r + 0.004, (lat[0], lat[0] + 5), lon, 0.014, (16, 1))
    mbox(p, "team", T(c.x, c.y + 0.167, c.z), (0.05, 0.008, 0.13), 0.003, 1)
    # O sol da equipa na lâmina do meio, por fora.
    a = math.radians(25)
    normal = Vector((side * math.cos(a), math.sin(a), 0.0))
    up = Vector((-side * math.sin(a), math.cos(a), 0.0))
    raio_solar(p, frame(c + normal * 0.164, up, front=-normal), 0.055, core=True, badge=True)
    # A guarda do pescoço: uma aba de ouro de pé na borda de dentro, com néon no cimo.
    guard = T(side * 0.36, 0.0, 0.0) @ Matrix.Rotation(math.radians(90), 4, "Y")
    s = SHOULDER_Y
    pts = [(0.1, s + 0.11), (0.1, s + 0.16), (0.035, s + 0.23), (-0.055, s + 0.21), (-0.11, s + 0.16), (-0.11, s + 0.11)]
    extruded(p, "trim", guard, pts, 0.02)
    for q0, q1 in zip(pts[1:5], pts[2:6]):
        rod(p, "glow", at(guard, q0[0], q0[1] + 0.008, 0), at(guard, q1[0], q1[1] + 0.008, 0), 0.007, 6)


def helio_shoulders(p):
    for side in (-1, 1):
        pin, drum = shoulder(p, side, 0.3, SHOULDER_Y, 0.01, 0.095, 0.075, 0.08, "dark")
        pauldron(p, side, drum)


# ======================================================================================
# Os braços: de cima, o esquerdo com a manopla e o escudo, o direito com a lança
# ======================================================================================
def knight_upper_arm(p, side, pin, elbow):
    mtube(p, "dark", axis_frame(pin, "z"), 0.034, 0.08, 12)
    rod(p, "dark", pin, elbow + Vector((0, 0.05, 0)), 0.036, 10)
    axis = (elbow - pin).normalized()
    m = frame(pin.lerp(elbow, 0.5), axis, front=(0, 0, -1))      # lon 0 = +X, 90 = frente
    lon = (-140, 140) if side > 0 else (40, 320)
    cyl_panel(p, "shell", m, 0.076, 0.2, lon, 0.02, (14, 1), radius_top=0.068)
    for v, r in ((-0.1, 0.08), (0.1, 0.072)):
        cyl_panel(p, "trim", sub(m, 0, v, 0), r, 0.016, lon, 0.014, (14, 1))
    # O bíceps: um pistão de ouro à frente do braço, do ombro ao cotovelo.
    piston(p, pin + Vector((0, -0.05, -0.07)), elbow + Vector((0, 0.07, -0.07)), 0.013)
    # O cotovelo: a dobradiça, o leque de ouro por fora e o sol aceso no eixo.
    hinge(p, T(*elbow), 0.07, 0.044, fork_len=0.09)
    fan(p, "trim", T(elbow.x + side * 0.072, elbow.y, elbow.z) @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.95)
    sun_bolt(p, axis_frame((elbow.x + side * 0.083, elbow.y, elbow.z), "x" if side > 0 else "-x"), 0.032)


def left_forearm(p):
    e, wr = ELBOW_L, WRIST_L
    m = frame(e, wr - e, front=(0.25, 0, -1))
    length = (wr - e).length
    mtube(p, "dark", sub(m, 0, length * 0.5, 0), 0.045, length, 12)
    cyl_panel(p, "shell", sub(m, 0, length * 0.46, 0), 0.08, length * 0.64, (-180, 180), 0.02, (16, 1), radius_top=0.068)
    lathe(p, "trim", sub(m, 0, length * 0.78, 0), [(0.066, 0.0), (0.078, 0.0), (0.094, 0.05), (0.088, 0.06), (0.064, 0.05), (0.066, 0.0)], 22)
    cyl_panel(p, "trim", sub(m, 0, length * 0.15, 0), 0.084, 0.016, (-180, 180), 0.014, (16, 1))
    # O pulso de dois eixos e a manopla de cinco dedos (a mão do BIT, maior), a palma para a coxa.
    wrist = sub(m, 0, length, 0)
    mring(p, "metal", wrist, 0.045, 0.01, 16, 5)
    mtube(p, "dark", sub(wrist, 0, 0.014, 0), 0.032, 0.03, 12)
    mtube(p, "metal", sub(wrist, 0, 0.026, 0, rot=(0, 0, 90)), 0.011, 0.09, 8)
    real_hand(p, sub(wrist, 0, 0.042, 0, rot=(0, -90, 0)), side=1, pose="relaxed", s=1.32)


def knight_shield(p):
    """O escudo de cavaleiro preso ao antebraço esquerdo, virado para fora e um pouco para a
    frente: marfim com o rebordo de ouro e o sol da equipa ao meio."""
    e, wr = ELBOW_L, WRIST_L
    out = Vector((-math.cos(math.radians(35)), 0.0, -math.sin(math.radians(35))))
    up = (e - wr).normalized()
    m = frame(e.lerp(wr, 0.45) + out * 0.1, up, front=out)
    pts = [(-0.17, 0.2), (0.17, 0.2), (0.17, 0.02), (0.12, -0.14), (0.0, -0.25), (-0.12, -0.14), (-0.17, 0.02)]
    extruded(p, "shell", m, pts, 0.026)
    for a, b in zip(pts, pts[1:] + pts[:1]):
        rod(p, "trim", at(m, a[0], a[1], 0.012), at(m, b[0], b[1], 0.012), 0.013, 8)
        ball(p, "trim", at(m, a[0], a[1], 0.012), 0.013, 8)
    ym = (m.to_3x3() @ Vector((0, 1, 0))).normalized()
    zm = (m.to_3x3() @ Vector((0, 0, 1))).normalized()
    raio_solar(p, frame(at(m, 0, 0.0, 0.014), ym, front=-zm), 0.11, core=True, badge=True)
    for v in (0.1, -0.06):
        mbox(p, "dark", sub(m, 0, v, -0.045), (0.07, 0.03, 0.07), 0.01)


SHIELD_R = 0.2                     # o raio da rodela do POENTE (sem os espigões)


def shield_face(r):
    """A altura da face abaulada da rodela, a `r` do centro."""
    return 0.04 - 0.012 * (r / SHIELD_R) ** 2


def poente_shield(p):
    """A rodela do POENTE, no antebraço esquerdo, no lugar do escudo do HÉLIO: redonda e abaulada,
    com o aro de ouro e doze espigões à volta (raios, compridos e curtos), o sol meio afundado no
    horizonte (a metade de cima acesa, a de baixo riscada a escuro), a barra de ouro do horizonte,
    os raios do sol-posto por cima e as rachas acesas por baixo."""
    e, wr = ELBOW_L, WRIST_L
    out = Vector((-math.cos(math.radians(35)), 0.0, -math.sin(math.radians(35))))
    up = (e - wr).normalized()
    centre = e.lerp(wr, 0.45) + out * 0.1
    # A face: X para o lado, Y para cima (para o cotovelo), Z para fora; a cúpula à volta do mesmo Z
    # (o "fora" endireitado ao longo do antebraço), senão a face e as peças nela não batem certo.
    g = frame(centre, up, front=out)
    normal = (g.to_3x3() @ Vector((0, 0, 1))).normalized()
    axis = frame(centre, normal, front=up)          # o Y local sai da face; o Z local sobe
    R = SHIELD_R
    lathe(p, "shell", axis, [(0.0, -0.014), (R - 0.01, -0.014), (R + 0.014, -0.006), (R + 0.014, 0.012)] +
          [(R * i / 5.0, shield_face(R * i / 5.0)) for i in range(5, -1, -1)], 40)
    mring(p, "trim", sub(axis, 0, 0.012, 0), R + 0.012, 0.014, 44, 6)
    lift = shield_face(0.0)

    def on_face(x, y, dz=0.0):
        return Vector(at(g, x, y, shield_face(math.hypot(x, y)) + dz))
    # O sol meio afundado: só a metade de cima, acesa e saliente, com o aro de ouro.
    sun_r = 0.1
    half = [(sun_r * math.cos(math.radians(a)), sun_r * math.sin(math.radians(a))) for a in range(0, 181, 10)]
    extruded(p, "glow", sub(g, 0, 0, lift + 0.006), half, 0.012)
    edge(p, "trim", [on_face(x * 1.08, y * 1.08, 0.012) for x, y in half], 0.009)
    # O horizonte: riscas escuras de lado a lado na metade de baixo, cada vez mais grossas (o sol
    # afunda-se nelas), a seguir o abaulado da face.
    for h, t in ((0.03, 0.012), (0.068, 0.016), (0.106, 0.02), (0.146, 0.024)):
        w = math.sqrt(max((R - 0.012) ** 2 - (h + t / 2) ** 2, 0.0))
        xs = [-w + 2 * w * i / 6.0 for i in range(7)]
        for x0, x1 in zip(xs, xs[1:]):
            slab(p, "dark", [on_face(x0, -h + t / 2, 0.004), on_face(x1, -h + t / 2, 0.004), on_face(x1, -h - t / 2, 0.004),
                             on_face(x0, -h - t / 2, 0.004)], 0.008)
    # A barra de ouro do horizonte, de um lado ao outro da face, por baixo do sol.
    xs = [-R * 0.94 + R * 1.88 * i / 10.0 for i in range(11)]
    edge(p, "trim", [on_face(x, -0.004, 0.012) for x in xs], 0.011)
    # Os raios do sol-posto: nove cunhas de ouro na metade de cima, compridas e curtas alternadas.
    for k, a in enumerate(range(10, 171, 20)):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        r0, r1, hw = sun_r + 0.02, (0.178 if k % 2 == 0 else 0.152), 0.016
        z = shield_face((r0 + r1) / 2) + 0.007
        extruded(p, "trim", sub(g, 0, 0, z), [(r0 * ca - hw * sa, r0 * sa + hw * ca), (r1 * ca, r1 * sa), (r0 * ca + hw * sa, r0 * sa - hw * ca)], 0.008)
    # Os doze espigões de ouro à volta do aro, como raios: compridos e curtos alternados.
    for k in range(12):
        a = math.radians(k * 30 + 15)
        d = Vector(at(g, math.cos(a), math.sin(a), 0.0)) - Vector(at(g, 0, 0, 0))
        base = Vector(at(g, math.cos(a) * (R + 0.006), math.sin(a) * (R + 0.006), 0.004))
        ln = 0.075 if k % 2 == 0 else 0.045
        lathe(p, "trim", frame(base, d), [(0.0, -0.01), (0.02, -0.01), (0.016, 0.012), (0.0, ln)], 8)
        if k % 2 == 0:
            mring(p, "glow", frame(base + d.normalized() * 0.012, d), 0.017, 0.005, 10, 4)
    # As braçadeiras por trás, ao antebraço.
    for v in (0.08, -0.05):
        mbox(p, "dark", sub(g, 0, v, -0.03), (0.07, 0.03, 0.06), 0.01)


E_R = ELBOW_R
AXIS = (MUZZLE - E_R).normalized()
REACH = (MUZZLE - E_R).length
FM = frame(E_R, AXIS, front=(0, 1, 0))         # o antebraço direito: u para fora, s ao longo dele, w para cima


def _vec(v):
    return [round(float(c), 5) for c in v]


def F(u, s, w, rot=(0, 0, 0)):
    return sub(FM, u, s, w, rot=rot)


# As peças que se mexem (rigs.json, pista "deploy": 0 = calmo, 1 = a lutar), como no bit_arms e no
# salvo_veteran: o nome do nó no jogo, o rig ("helio7" = a espada do HÉLIO, "helio7x" = a lança do
# POENTE), o pai ("Arm", "RForearm", "Gun"), o pivô (u, s, w no referencial do antebraço) e as
# chaves. As peças estão modeladas a lutar (a espada fora): as chaves dizem por onde vêm.
PIECES = []
RIG = {}


def K(t, off=(0.0, 0.0, 0.0), axis=(1.0, 0.0, 0.0), deg=0.0):
    return (t, off, axis, deg)


def piece(name, rig, parent, pivot, keys, show=None):
    def register(fn):
        PIECES.append({"fn": fn, "name": name, "rig": rig, "parent": parent, "pivot": pivot, "keys": keys, "show": show})
        return fn
    return register


def right_forearm(p):
    """O braçal direito (o HÉLIO e o POENTE): marfim com anéis de ouro e néon em cima, fechado e
    oco por dentro (é lá que a lâmina ou a lança recolhem), e o punho de ouro aceso na boca, por
    onde saem."""
    m = FM
    mbox(p, "dark", sub(m, 0, 0.03, 0), (0.07, 0.08, 0.08), 0.012, 1)
    lathe(p, "shell", m, [(0.0, 0.06), (0.075, 0.07), (0.095, 0.13), (0.1, 0.3), (0.088, 0.4), (0.0, 0.41)], 24)
    for v in (0.13, 0.36):
        mring(p, "trim", sub(m, 0, v, 0), 0.1, 0.012, 24, 5)
    for i in range(3):
        mbox(p, "glow", sub(m, -0.03 + i * 0.03, 0.24, 0.096), (0.014, 0.06, 0.008), 0.003, 1)
    lathe(p, "trim", sub(m, 0, 0.4, 0), [(0.05, 0.0), (0.095, 0.0), (0.098, 0.03), (0.07, 0.05), (0.05, 0.05), (0.05, 0.0)], 26)
    mring(p, "glow", sub(m, 0, 0.432, 0), 0.084, 0.008, 26, 4)


def helio_arms(p, poente=False):
    """A peça fixa dos braços: os dois braços de cima, o antebraço esquerdo com a manopla e o
    escudo (o do HÉLIO, em bico com o sol; o do POENTE, a rodela do poente). O antebraço direito é
    do rig: desce quando ele está calmo."""
    for side in (-1, 1):
        pin = Vector((side * PIN_X, SHOULDER_Y - 0.12, 0.01))
        knight_upper_arm(p, side, pin, ELBOW_L if side < 0 else ELBOW_R)
    left_forearm(p)
    if poente:
        poente_shield(p)
    else:
        knight_shield(p)


# ======================================================================================
# A Espada Solar do HÉLIO (rig "helio7"): a mão transforma-se na espada, como a mão do BIT no
# canhão. Calmo, o antebraço desce e a mão sai pelo sol da boca do braçal, aberta, com a palma
# para a coxa. A lutar, o antebraço levanta-se, a mão fecha-se, dobra para baixo e corre para trás
# nas calhas por baixo do braçal; os três troços da lâmina saem um a um de dentro do braçal pelo
# furo do sol e encaixam-se, cada um mais estreito, e os seis raios da guarda, deitados para a
# frente, abrem à volta do sol quando a ponta tranca.
# ======================================================================================
SUN_S = 0.465                      # o sol da guarda, à boca do braçal, virado para a ponta
SUN_R = 0.126                      # (o furo do sol deixa passar a lâmina e o pulso)
WRIST_H = (0.0, 0.475, 0.0)        # o pulso da mão (u, s, w), no furo do sol
# Os três troços da lâmina: início, fim, largura atrás, largura à frente (0 = a ponta), espessura
# do miolo de marfim (os gumes de ouro são mais finos e mais largos: cada troço cabe no de trás).
BLADES = ((0.47, 0.86, 0.09, 0.084, 0.022),
          (0.83, 1.21, 0.08, 0.074, 0.018),
          (1.18, REACH, 0.07, 0.0, 0.016))
RAYS = (0, 60, 120, 180, 240, 300)  # os raios da guarda que abrem (graus, de +u para +w), a seguir aos curtos do sol
# A mão (modelada calma): fecha, dobra para baixo à frente do sol, desce abaixo dele e corre para
# trás, deitada nas calhas por baixo do braçal.
HAND_KEYS = [K(0.0), K(0.1), K(0.2, (0, 0.04, -0.02), deg=-90.0), K(0.3, (0, 0.04, -0.16), deg=-90.0),
             K(0.4, (0, -0.12, -0.16), deg=-180.0), K(0.46, (0, -0.13, -0.16), deg=-180.0)]


def sword_cuff(p):
    """A boca do braçal da espada: o sol da equipa, virado para a ponta (a lâmina e o pulso saem
    pelo furo), e por baixo do braçal as calhas onde corre a mão dobrada."""
    up = (FM.to_3x3() @ Vector((0, 0, 1))).normalized()
    raio_solar(p, frame(at(FM, 0, SUN_S, 0), up, front=-AXIS), SUN_R)
    for su in (-1, 1):
        rod(p, "metal", at(FM, su * 0.035, 0.16, -0.104), at(FM, su * 0.035, 0.42, -0.094), 0.006, 8)
    mbox(p, "dark", F(0, 0.29, -0.101), (0.05, 0.26, 0.01), 0.003, 1)


def _right_hand(p, pose):
    """A mão direita (calma, a sair pelo sol): o pulso no furo e a manopla de cinco dedos (a do BIT,
    maior, como a esquerda), com a palma para a coxa."""
    wrist = F(*WRIST_H)
    mtube(p, "dark", wrist, 0.03, 0.04, 12)
    mring(p, "metal", sub(wrist, 0, 0.022, 0), 0.032, 0.008, 14, 4)
    mtube(p, "metal", sub(wrist, 0, 0.028, 0, rot=(0, 0, 90)), 0.01, 0.08, 8)
    real_hand(p, sub(wrist, 0, 0.034, 0, rot=(0, 90, 0)), side=-1, pose=pose, s=1.32)


def blade_segment(p, i):
    """Um troço da lâmina, de pé (os gumes em cima e em baixo): o contorno de ouro (os gumes), o
    miolo de marfim mais grosso, o risco de néon ao meio nas duas faces e, à frente, o anel que
    tranca o troço seguinte (o da ponta acaba em bico)."""
    s0, s1, w0, w1, t = BLADES[i]
    plane = FM @ Matrix.Rotation(math.radians(90), 4, "Y")     # XY local = (-w, s); Z local = u
    tip = w1 == 0.0
    mid = s0 + (s1 - s0) * 0.62
    if tip:
        rim = [(-w0 / 2, s0), (w0 / 2, s0), (w0 * 0.46, mid), (0.0, s1), (-w0 * 0.46, mid)]
        core = [(-w0 / 2 + 0.008, s0), (w0 / 2 - 0.008, s0), (w0 * 0.46 - 0.008, mid), (0.0, s1 - 0.03), (-w0 * 0.46 + 0.008, mid)]
    else:
        rim = [(-w0 / 2, s0), (w0 / 2, s0), (w1 / 2, s1), (-w1 / 2, s1)]
        core = [(-w0 / 2 + 0.008, s0), (w0 / 2 - 0.008, s0), (w1 / 2 - 0.008, s1), (-w1 / 2 + 0.008, s1)]
    extruded(p, "trim", plane, rim, t * 0.55)
    extruded(p, "shell", plane, core, t)
    end = mid if tip else s1 - 0.03
    for su in (-1, 1):
        mbox(p, "glow", F(su * (t / 2 + 0.0005), (s0 + 0.03 + end) / 2, 0), (0.002, end - s0 - 0.03, 0.01), 0.0008, 1)
    if i == 0:
        mbox(p, "trim", F(0, s1 - 0.013, 0), (0.03, 0.026, 0.092), 0.005, 1)
    elif not tip:
        mbox(p, "trim", F(0, s1 - 0.01, 0), (0.012, 0.02, 0.082), 0.003, 1)


@piece("RForearm", "helio7", "Arm", (0, 0, 0), [K(0.0, deg=-62.0), K(0.36)])
def helio7_rforearm(p):
    right_forearm(p)
    sword_cuff(p)


# A mão aberta (calma) e fechada (a dobrar e dobrada), com as mesmas chaves, como no BIT.
@piece("RHand", "helio7", "RForearm", WRIST_H, HAND_KEYS, show=[-1.0, 0.1])
def helio7_rhand_open(p):
    _right_hand(p, "relaxed")


@piece("RFist", "helio7", "RForearm", WRIST_H, HAND_KEYS, show=[0.1, 2.0])
def helio7_rhand_fist(p):
    _right_hand(p, "fist")


# Os troços saem um a um de dentro do braçal (onde estão uns dentro dos outros) e trancam.
@piece("RBladeA", "helio7", "RForearm", (0, BLADES[0][0], 0),
       [K(0.0, (0, -0.435, 0)), K(0.44, (0, -0.435, 0)), K(0.58, (0, 0.006, 0)), K(0.62)])
def helio7_rblade_a(p):
    blade_segment(p, 0)


@piece("RBladeB", "helio7", "RForearm", (0, BLADES[1][0], 0),
       [K(0.0, (0, -0.79, 0)), K(0.54, (0, -0.79, 0)), K(0.7, (0, 0.006, 0)), K(0.74)])
def helio7_rblade_b(p):
    blade_segment(p, 1)


# A ponta é o cano do jogo ("helio7_gun"): o tiro sai do bico.
@piece("Gun", "helio7", "RForearm", (0, BLADES[2][0], 0),
       [K(0.0, (0, -1.15, 0)), K(0.66, (0, -1.15, 0)), K(0.82, (0, 0.008, 0)), K(0.86)])
def helio7_gun(p):
    blade_segment(p, 2)


# Os seis raios da guarda: deitados para trás sobre o braçal (calmo), abrem à volta do sol quando a
# ponta tranca.
for _i, _a in enumerate(RAYS):
    _r = math.radians(_a)
    _axis = (-math.sin(_r), 0.0, math.cos(_r))      # a tangente: -90° deita o raio para trás, sobre o braçal

    def _ray(p, a=_r):
        c, s_ = math.cos(a), math.sin(a)
        face = F(0, SUN_S + 0.004, 0, rot=(90, 0, 0))     # XY local = (u, w); Z local = -s
        for role, r0, r1, h, z in (("trim", 0.112, 0.22, 0.017, 0.0), ("glow", 0.12, 0.2, 0.007, -0.008)):
            extruded(p, role, sub(face, 0, 0, z), [(r0 * c - h * s_, r0 * s_ + h * c), (r1 * c, r1 * s_), (r0 * c + h * s_, r0 * s_ - h * c)], 0.012 if role == "trim" else 0.006)
    _ray.__name__ = "helio7_rray%d" % _i
    piece("RRay%d" % _i, "helio7", "RForearm", (0.112 * math.cos(_r), SUN_S + 0.004, 0.112 * math.sin(_r)),
          [K(0.0, axis=_axis, deg=-90.0), K(0.84, axis=_axis, deg=-90.0), K(0.92, axis=_axis, deg=8.0), K(0.96)])(_ray)


# ======================================================================================
# As pernas, compridas e esguias: anca de rótula, coxote com a escarcela e a aresta de ouro,
# joelheira de leque, greva em bico com a aresta de néon e sapato de lâminas com a biqueira
# comprida que dobra (no espaço da perna: anca na origem, chão em y = -0,9)
# ======================================================================================
def helio_leg(p, out):
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = ANKLE_Y
    mech_parts.LAST_TOE = (TOE_Y, TOE_Z)
    g = GROUND
    ox = "x" if out > 0 else "-x"
    sideways = Matrix.Rotation(math.radians(90), 4, "Y")
    thigh_c = KNEE_Y * 0.5
    shin_c = (KNEE_Y + ANKLE_Y) / 2
    with zone(p, "_thigh"):
        ball(p, "metal", (0, 0, 0), 0.05, 16)
        mring(p, "dark", axis_frame((out * 0.028, 0, 0), ox), 0.045, 0.011, 18, 4)
        rod(p, "dark", (out * 0.01, -0.02, 0), (0, KNEE_Y + 0.03, 0), 0.034, 12)
        # O coxote: uma chapa oval que enche a coxa à frente e dos lados, mais larga em cima, como um
        # músculo, debruada a ouro em cima e com a aresta de ouro pela frente.
        cuisse = Vector((0.0, -0.18, -0.008))
        ellip(p, "shell", cuisse, (0.098, 0.2, 0.102), (-76, 66), (-205, 25), 0.02, (16, 8))
        ellip(p, "trim", cuisse, (0.102, 0.204, 0.106), (60, 68), (-203, 23), 0.014, (16, 1))
        crest(p, cuisse, 0.2, 0.102, -62, 54, lambda t: 0.01, thick=0.012, n=8, neon=False)
        # As escarcelas: três lâminas à frente e por fora do alto da coxa, a tapar a junta da anca.
        tasset = (-150, 10) if out > 0 else (-190, -30)
        for y, r in ((0.03, 0.13), (-0.035, 0.126), (-0.1, 0.122)):
            cyl_panel(p, "shell", T(0, y, 0), r, 0.075, tasset, 0.018, (10, 1), radius_top=r + 0.008)
            cyl_panel(p, "trim", T(0, y - 0.036, 0), r + 0.004, 0.012, tasset, 0.012, (10, 1))
        sun_bolt(p, axis_frame((out * 0.137, 0.035, 0.0), ox), 0.02)
        piston(p, (0, -0.06, 0.07), (0, KNEE_Y + 0.07, 0.06), 0.014)
        sphere_panel(p, "shell", T(0, KNEE_Y, -0.03), 0.078, (-50, 70), (-160, -20), 0.018, (10, 6))
        sphere_panel(p, "trim", T(0, KNEE_Y, -0.03), 0.081, (-53, -45), (-158, -22), 0.012, (10, 1))
        fan(p, "trim", T(out * 0.072, KNEE_Y, 0.0) @ sideways, 0.8, 0.014)
        sun_bolt(p, axis_frame((out * 0.081, KNEE_Y, 0.0), ox), 0.03)
    with zone(p, "_shin"):
        mtube(p, "dark", axis_frame((0, KNEE_Y, 0), "x"), 0.045, 0.11, 16, bevel=0.005)
        rod(p, "dark", (0, KNEE_Y - 0.02, 0), (0, ANKLE_Y + 0.02, 0), 0.03, 12)
        # A greva: a chapa da frente, oval, mais larga em cima; atrás, a barriga da perna.
        greave = Vector((0.0, KNEE_Y - 0.17, -0.006))
        ellip(p, "shell", greave, (0.082, 0.2, 0.086), (-80, 66), (-215, 35), 0.018, (16, 8))
        ellip(p, "trim", greave, (0.086, 0.204, 0.09), (60, 68), (-213, 33), 0.012, (16, 1))
        ellip(p, "shell", Vector((0.0, KNEE_Y - 0.12, 0.022)), (0.074, 0.13, 0.076), (-70, 65), (25, 155), 0.016, (10, 6))

        def front_z(y):
            q = 1.0 - ((y - greave.y) / 0.2) ** 2
            return greave.z - 0.086 * math.sqrt(max(q, 0.0))
        # O bico de ouro da greva, por baixo da joelheira, e a aresta com néon pela frente abaixo.
        top, low, bot = KNEE_Y - 0.035, KNEE_Y - 0.13, ANKLE_Y + 0.05
        slab(p, "trim", [(-0.05, top, front_z(top) - 0.006), (0.05, top, front_z(top) - 0.006),
                         (0.004, low, front_z(low) - 0.006), (-0.004, low, front_z(low) - 0.006)], 0.014)
        slab(p, "trim", [(0, low, front_z(low) + 0.002), (0, bot, front_z(bot) + 0.002), (0, bot, front_z(bot) - 0.012),
                         (0, low, front_z(low) - 0.014)], 0.012)
        rod(p, "glow", (0, low - 0.01, front_z(low - 0.01) - 0.016), (0, bot + 0.01, front_z(bot + 0.01) - 0.014), 0.005, 6)
    with zone(p, "_foot"):
        mtube(p, "dark", axis_frame((0, ANKLE_Y, 0), "x"), 0.04, 0.1, 14, bevel=0.005)
        sun_bolt(p, axis_frame((out * 0.053, ANKLE_Y, 0.0), ox), 0.025)
        for s_ in (-1, 1):
            mbox(p, "dark", T(s_ * 0.046, ANKLE_Y - 0.04, 0.0), (0.018, 0.08, 0.065), 0.006)
        mbox(p, "rubber", T(0, g + 0.014, -0.015), (0.13, 0.028, 0.24), 0.01)
        mbox(p, "dark", T(0, g + 0.048, -0.01), (0.115, 0.05, 0.2), 0.012)
        a, b = Vector((0, ANKLE_Y - 0.01, -0.045)), Vector((0, g + 0.062, TOE_Z))
        nrm = Vector((0, -(b - a).z, (b - a).y)).normalized()
        if nrm.y < 0:
            nrm = -nrm
        for t0, t1, lift, w0, w1 in ((0.0, 0.42, 0.0, 0.12, 0.124), (0.34, 0.72, 0.007, 0.124, 0.128), (0.64, 1.0, 0.014, 0.128, 0.132)):
            q0, q1 = a.lerp(b, t0) + nrm * (0.012 + lift), a.lerp(b, t1) + nrm * (0.012 + lift)
            slab(p, "shell", [(-w0 / 2, q0.y, q0.z), (w0 / 2, q0.y, q0.z), (w1 / 2, q1.y, q1.z), (-w1 / 2, q1.y, q1.z)], 0.016)
            e0 = q1 + (q0 - q1).normalized() * 0.012
            slab(p, "trim", [(-w1 / 2 - 0.002, e0.y, e0.z), (w1 / 2 + 0.002, e0.y, e0.z), (w1 / 2 + 0.002, q1.y + 0.002, q1.z),
                             (-w1 / 2 - 0.002, q1.y + 0.002, q1.z)], 0.02)
        mbox(p, "trim", T(0, g + 0.048, 0.09), (0.12, 0.055, 0.04), 0.012)
        for s_ in (-1, 1):
            mbox(p, "shell", T(s_ * 0.063, g + 0.044, -0.015), (0.012, 0.048, 0.19), 0.004, 1)
    with zone(p, "_toe"):
        tip = frame((0, g + 0.03, TOE_Z - 0.075), (0, 0, -1), front=(0, 1, 0))
        mbox(p, "shell", tip, (0.125, 0.15, 0.05), 0.014, 2, taper=(0.35, 0.5))
        mbox(p, "rubber", T(0, g + 0.01, TOE_Z - 0.065), (0.11, 0.02, 0.13), 0.006)
        ball(p, "trim", (0, g + 0.026, TOE_Z - 0.152), 0.016, 10)


# ======================================================================================
# HÉLIO POENTE (a versão difícil): o cavaleiro do sol-posto, nas cores do poente da paleta do
# roster. Atrás das asas, o sol inteiro de raios do POENTE de sempre, a afundar-se no horizonte; e
# adereços novos: a couraça rachada pela luz do sol do peito, espigões de ouro nas ombreiras, a
# auréola partida e as asas do elmo (o chapéu), e a lança de chama com o sol poente na guarda.
# ======================================================================================
SUNSET_C = Vector((0.0, 1.76, 0.6))     # o centro do sol poente, atrás das asas (fora do plano delas)
SUNSET_K = 0.8                          # a escala do sol do POENTE de sempre (mech_cast.helio_x_extra)


def sunset_disc(p):
    """O sol do POENTE de sempre: o disco vermelho com o núcleo aceso dos dois lados, as coroas de
    ouro e de luz e os doze raios alternados. De novo, o horizonte: riscas escuras na metade de
    baixo do núcleo, cada vez mais grossas, como o sol a afundar-se; e o mastro que o segura."""
    k = SUNSET_K
    m = T(*SUNSET_C) @ Matrix.Rotation(math.radians(90), 4, "X")
    lathe(p, "shell", m, [(0.0, -0.014), (0.46 * k, -0.014), (0.46 * k, 0.014), (0.0, 0.014)], 48)
    for z0, z1 in ((0.014, 0.026), (-0.026, -0.014)):
        lathe(p, "glow", m, [(0.0, z0), (0.34 * k, z0), (0.34 * k, z1), (0.0, z1)], 40)
    mring(p, "trim", m, 0.36 * k, 0.012, 48, 5)
    mring(p, "glow", m, 0.41 * k, 0.018, 52, 5)
    mring(p, "trim", m, 0.5 * k, 0.026, 56, 6)
    mring(p, "glow", m, 0.56 * k, 0.012, 60, 5)
    centre = Vector(at(m, 0, 0, 0))
    for i in range(12):
        a = math.radians(i * 30)
        root = Vector(at(m, math.cos(a) * 0.52 * k, 0.0, math.sin(a) * 0.52 * k))
        long = i % 2 == 0
        lathe(p, "glow", frame(root, root - centre, front=(0, 0, 1)), [(0.036 if long else 0.028, 0.0), (0.0, (0.26 if long else 0.16) * k)], 8)
    rg = 0.34 * k
    for h, t in ((0.045, 0.009), (0.095, 0.014), (0.142, 0.019), (0.186, 0.024), (0.226, 0.03)):
        w = math.sqrt(max(rg * rg - (h + t / 2) ** 2, 0.0))
        for s in (-1, 1):
            mbox(p, "dark", T(0.0, SUNSET_C.y - h, SUNSET_C.z + s * 0.029), (2 * w, t, 0.008), 0.002, 1)
    top = Vector((0.0, WING_Y + 0.07, 0.19))
    end = Vector((0.0, SUNSET_C.y - 0.08, SUNSET_C.z - 0.026))
    rod(p, "metal", top, end, 0.02, 8)
    for v in (0.2, 0.55):
        mring(p, "trim", frame(top.lerp(end, v), end - top), 0.026, 0.008, 10, 4)
    mring(p, "trim", frame(end - (end - top).normalized() * 0.012, end - top), 0.03, 0.01, 12, 4)


def on_facet(quad, s, t, lift):
    """Um ponto da face da couraça com os cantos `quad` (cimo-meio, cimo-lado, baixo-lado,
    baixo-meio), `s` do meio para o lado e `t` de cima para baixo, `lift` para fora dela."""
    a, b, c, d = quad
    q = a.lerp(b, s).lerp(d.lerp(c, s), t)
    n = (c - a).cross(d - b).normalized()
    if n.z > 0:
        n = -n
    return q + n * lift


# As rachas da couraça (s, t em cada face), a sair do medalhão do sol para fora, com um ramo.
CRACKS_UP = (((0.4, 0.75), (0.52, 0.56), (0.49, 0.4), (0.64, 0.24), (0.7, 0.06)),
             ((0.49, 0.4), (0.34, 0.25), (0.3, 0.1)),
             ((0.43, 0.97), (0.6, 0.88), (0.74, 0.7), (0.9, 0.64)))
CRACKS_LOW = (((0.37, 0.47), (0.5, 0.55), (0.55, 0.72), (0.7, 0.8), (0.74, 0.96)),)


def armour_cracks(p):
    """A couraça rachada pela luz do sol do peito: riscos acesos com as bordas queimadas, do
    medalhão para fora, nas duas faces da frente de cada lado."""
    for side in (-1, 1):
        up = [mx(q, side) for q in (F_TOP_C, F_TOP_S, F_MID_S, F_MID_C)]
        low = [mx(q, side) for q in (F_MID_C, F_MID_S, F_LOW_S, F_LOW_C)]
        for quad, strokes in ((up, CRACKS_UP), (low, CRACKS_LOW)):
            for stroke in strokes:
                edge(p, "dark", [on_facet(quad, s, t, 0.011) for s, t in stroke], 0.009)
                edge(p, "glow", [on_facet(quad, s, t, 0.015) for s, t in stroke], 0.0055)


def pauldron_spikes(p):
    """Três espigões de ouro em cada ombreira, deitados para fora e para trás, com um anel aceso
    na base."""
    for side in (-1, 1):
        c = Vector((side * (PIN_X + 0.02), SHOULDER_Y + 0.03, 0.01))
        for lon, lat, ln in ((-40, 60, 0.13), (8, 62, 0.18), (56, 56, 0.13)):
            lo = math.radians(lon if side > 0 else 180 - lon)
            la = math.radians(lat)
            u = Vector((math.cos(la) * math.cos(lo), math.sin(la), math.cos(la) * math.sin(lo)))
            base = c + u * 0.158
            d = (u + Vector((0.0, 0.6, 0.35))).normalized()
            lathe(p, "trim", frame(base, d), [(0.0, -0.012), (0.032, -0.012), (0.028, 0.014), (0.0, ln)], 10)
            mring(p, "glow", frame(base + d * 0.018, d), 0.029, 0.007, 12, 4)


def poente_extra(p):
    sunset_disc(p)
    armour_cracks(p)
    pauldron_spikes(p)


def helm_point(lon, lat, lift=0.0):
    """Um ponto do elmo (lon 0 = +X, -90 = frente; lat 0 = o equador), `lift` para fora."""
    c = HEAD_C
    rx, ry, rz = (r + lift for r in HR)
    lo, la = math.radians(lon), math.radians(lat)
    return Vector((c.x + rx * math.cos(la) * math.cos(lo), c.y + ry * math.sin(la), c.z + rz * math.cos(la) * math.sin(lo)))


def helm_normal(lon, lat):
    q = helm_point(lon, lat) - HEAD_C
    rx, ry, rz = HR
    return Vector((q.x / rx ** 2, q.y / ry ** 2, q.z / rz ** 2)).normalized()


# Uma língua de fogo: a gota torta dos raios da coroa (a ponta ligeiramente para o lado).
TONGUE = [(0.0, 0.0), (0.045, 0.0), (0.052, 0.06), (0.044, 0.13), (0.03, 0.2), (0.014, 0.29), (0.0, 0.42),
          (-0.008, 0.33), (-0.022, 0.25), (-0.03, 0.17), (-0.04, 0.1), (-0.046, 0.04), (-0.04, 0.0)]


def flame_plate(p, m, sx, sy, thick, role="trim", glow=True, outline=None):
    """Uma chama plana (o contorno FLAME, ou `outline`, `sx` vezes a largura e `sy` vezes a altura)
    no plano XY local de `m`, a subir pelo Y local, com os gumes acesos."""
    shape = outline if outline is not None else FLAME
    pts = [(x * sx, y * sy) for x, y in shape]
    extruded(p, role, m, pts, thick)
    if glow:
        n = len(pts)
        for a, b in zip(pts[1:n - 1], pts[2:n]):
            rod(p, "glow", at(m, a[0] * 1.1, a[1], 0), at(m, b[0] * 1.1, b[1], 0), 0.0045, 6)


def poente_hat(p):
    """O chapéu do POENTE, no lugar, na junta da cabeça: a auréola partida por cima do elmo (um
    aro de luz com um bocado solto, caído e torto); a coroa de cinco raios em chama a subir da
    testa, presos a um diadema de ouro (o do meio, o mais alto, à frente da crista); as asas do
    elmo, quatro penas de ouro de cada lado com néon, deitadas para trás; o penacho de chama da
    crista para trás; e dois espigões de ouro em cada face, para trás e para baixo. A fenda dos
    olhos (o ecrã das emoções) fica livre."""
    c = HEAD_C
    # A coroa de raios em chama, no diadema (mais alto ao meio).
    def crown_lat(lon):
        return 30.0 + 8.0 * max(0.0, 1.0 - abs(lon + 90.0) / 60.0)
    edge(p, "trim", [helm_point(lon, crown_lat(lon), 0.006) for lon in range(-156, -23, 6)], 0.01)
    edge(p, "glow", [helm_point(lon, crown_lat(lon) - 3.0, 0.012) for lon in range(-150, -29, 6)], 0.004)
    for lon, sx, sy in ((-90, 0.62, 0.46), (-64, 0.54, 0.36), (-116, 0.54, 0.36), (-40, 0.48, 0.28), (-140, 0.48, 0.28)):
        lat = crown_lat(lon)
        n = helm_normal(lon, lat)
        d = (Vector((0.0, 1.0, 0.0)) + n * 0.5).normalized()
        m = frame(helm_point(lon, lat, -0.002), d, front=n)
        # As línguas de cada lado tortas para fora (o contorno ao espelho, não a matriz).
        shape = [(-x, y) for x, y in TONGUE] if lon > -90 else TONGUE
        flame_plate(p, m, sx, sy, 0.014, outline=shape)
    # O penacho de chama, da crista para trás: três labaredas no plano do meio, a luz por fora e o
    # ouro por dentro.
    for theta, tilt, sx, sy in ((118, 42, 0.62, 0.5), (138, 64, 0.56, 0.46), (158, 86, 0.48, 0.4)):
        t = math.radians(theta)
        base = Vector((c.x, c.y + (HR[1] + 0.012) * math.sin(t), c.z - (HR[2] + 0.012) * math.cos(t)))
        a = math.radians(tilt)
        m = frame(base, (0.0, math.cos(a), math.sin(a)), front=(1, 0, 0))
        flame_plate(p, m, sx, sy, 0.01, role="glow", glow=False)
        flame_plate(p, m, sx * 0.62, sy * 0.72, 0.018, role="trim", glow=False)
    # Dois espigões de ouro em cada face, para trás e para baixo, com o anel aceso na base.
    for side in (-1, 1):
        for lon0, lat, ln in ((-158, -10, 0.12), (-160, -30, 0.095)):
            lon = lon0 if side < 0 else -180.0 - lon0
            base = helm_point(lon, lat, 0.02)
            d = Vector((side * 0.55, -0.4, 1.0)).normalized()
            lathe(p, "trim", frame(base, d), [(0.0, -0.01), (0.022, -0.01), (0.018, 0.012), (0.0, ln)], 8)
            mring(p, "glow", frame(base + d * 0.012, d), 0.019, 0.005, 10, 4)
    R = 0.19
    halo = T(0.0, c.y + 0.33, 0.03) @ Matrix.Rotation(math.radians(-12), 4, "X")

    def arc(m, a0, a1, r, n):
        return [Vector(at(m, r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), 0.0,
                          r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))) for i in range(n + 1)]
    for m, a0, a1, n in ((halo, -50, 205, 22), (sub(halo, -0.02, -0.075, -0.02, rot=(-22, 0, 16)), 236, 266, 4)):
        edge(p, "glow", arc(m, a0, a1, R, n), 0.016)
        edge(p, "trim", arc(m, a0 + 3, a1 - 3, R + 0.024, n), 0.006)
        # As pontas partidas: um bico em cada ponta do aro, a seguir a curva.
        for a, s in ((a0, -1), (a1, 1)):
            q0, q1 = arc(m, a - s * 4, a, R, 1)
            lathe(p, "glow", frame(q1, q1 - q0), [(0.0, -0.004), (0.017, -0.004), (0.0, 0.034)], 8)
    for side in (-1, 1):
        m = T(side * 0.152, c.y + 0.035, c.z + 0.03) @ Matrix.Rotation(math.radians(90), 4, "Y")
        for (bx, by), ang, ln, w in (((0.0, 0.0), 172, 0.2, 0.055), ((-0.01, 0.014), 150, 0.27, 0.058), ((-0.02, 0.028), 128, 0.25, 0.055),
                                     ((-0.028, 0.04), 106, 0.19, 0.05)):
            feather(p, "trim", m, (bx, by), ang, ln, w, thickness=0.014)
            a = math.radians(ang)
            rod(p, "glow", at(m, bx + math.cos(a) * 0.03, by + math.sin(a) * 0.03, side * 0.009),
                at(m, bx + math.cos(a) * ln * 0.72, by + math.sin(a) * ln * 0.72, side * 0.009), 0.005, 6)


FLAME = [(0.0, 0.0), (0.05, 0.03), (0.068, 0.09), (0.045, 0.145), (0.062, 0.2), (0.038, 0.255), (0.046, 0.3), (0.0, 0.43),
         (-0.046, 0.3), (-0.038, 0.255), (-0.062, 0.2), (-0.045, 0.145), (-0.068, 0.09), (-0.05, 0.03)]


def flame_blade(p, blade, k, thick):
    """Uma lâmina em chama no plano XY local de `blade` (Y ao longo da lança), `k` vezes a largura,
    com os gumes acesos e um risco de néon ao meio nas duas faces."""
    pts = [(x * k, y) for x, y in FLAME]
    extruded(p, "metal", blade, pts, thick)
    for a, b in zip(pts[1:13], pts[2:14]):
        rod(p, "glow", at(blade, a[0] * 1.08, a[1], 0), at(blade, b[0] * 1.08, b[1], 0), 0.006 * min(k, 1.0) ** 0.5, 6)
    for z in (-thick * 0.56, thick * 0.56):
        rod(p, "glow", at(blade, 0, 0.05, z), at(blade, 0, 0.34, z), 0.005 * thick / 0.016, 6)


# A Lança do POENTE (rig "helio7x"). Calmo, o antebraço desce um pouco, meia lança recolhe para
# dentro do braçal (é comprida demais para caber toda) e a lâmina deitada da chama fecha-se contra
# a de pé; a lutar, o antebraço levanta-se, a lança avança pelo punho de ouro e a chama abre em cruz.
@piece("RForearm", "helio7x", "Arm", (0, 0, 0), [K(0.0, deg=-30.0), K(0.36)])
def helio7x_rforearm(p):
    right_forearm(p)


@piece("Gun", "helio7x", "RForearm", (0, 0.44, 0), [K(0.0, (0, -0.32, 0)), K(0.3, (0, -0.32, 0)), K(0.56, (0, 0.008, 0)), K(0.6)])
def helio7x_gun(p):
    """A lança do POENTE (o cano do jogo): a haste de ouro da lança solar, o sol poente a fazer de
    guarda (meio disco aceso, o horizonte de ouro e cinco raios) e a ponta em chama, a lâmina
    ondulada de pé com os gumes acesos (a deitada é a RFlame)."""
    m = FM
    L = REACH
    lathe(p, "metal", m, [(0.0, 0.44), (0.036, 0.45), (0.034, 0.55), (0.03, L - 0.45), (0.04, L - 0.41), (0.0, L - 0.4)], 16)
    for v in (0.56, 0.62, 0.68):
        mring(p, "trim", sub(m, 0, v, 0), 0.038, 0.009, 16, 5)
    up = (FM.to_3x3() @ Vector((0, 0, 1))).normalized()
    g = frame(at(m, 0, L - 0.43, 0), up, front=-AXIS)
    R = 0.075
    half = [(R * math.cos(math.radians(a)), R * math.sin(math.radians(a))) for a in range(0, 181, 15)]
    extruded(p, "shell", g, half, 0.02)
    for z in (-0.011, 0.011):
        extruded(p, "glow", sub(g, 0, 0, z), [(x * 0.78, y * 0.78) for x, y in half], 0.006)
    mbox(p, "trim", sub(g, 0, -0.006, 0), (R * 2.5, 0.016, 0.03), 0.005, 1)
    for a in (18, 54, 90, 126, 162):
        r_ = math.radians(a)
        cs, sn = math.cos(r_), math.sin(r_)
        r0, r1, hw = R * 1.06, R * 1.06 + (0.05 if a == 90 else 0.036), 0.012
        extruded(p, "glow", g, [(r0 * cs - hw * sn, r0 * sn + hw * cs), (r1 * cs, r1 * sn), (r0 * cs + hw * sn, r0 * sn - hw * cs)], 0.01)
    flame_blade(p, sub(m, 0, L - 0.42, 0) @ Matrix.Rotation(math.radians(90), 4, "Y"), 1.0, 0.016)
    ball(p, "glow", at(m, 0, L - 0.41, 0), 0.024, 12)


# A lâmina deitada da chama (mais fina, cabe dentro da de pé): roda 90° à volta da lança para abrir.
@piece("RFlame", "helio7x", "Gun", (0, REACH - 0.42, 0),
       [K(0.0, axis=(0, 1, 0), deg=90.0), K(0.56, axis=(0, 1, 0), deg=90.0), K(0.7, axis=(0, 1, 0), deg=-8.0), K(0.74)])
def helio7x_rflame(p):
    flame_blade(p, sub(FM, 0, REACH - 0.42, 0), 0.72, 0.012)


def write_rigs():
    """Os nós, pivôs (espaço do corpo) e chaves (deslocamento e quaternião) dos dois rigs."""
    from mathutils import Quaternion
    rot = FM.to_3x3()
    for rig in ("helio7", "helio7x"):
        nodes = []
        for pc in PIECES:
            if pc["rig"] != rig:
                continue
            keys = []
            for t, off, axis, deg in pc["keys"]:
                q = Quaternion((rot @ Vector(axis)).normalized(), math.radians(deg))
                keys.append([round(t, 4), _vec(rot @ Vector(off)), [round(q.x, 6), round(q.y, 6), round(q.z, 6), round(q.w, 6)]])
            node = {"name": pc["name"], "part": pc["fn"].__name__, "parent": pc["parent"], "track": "deploy",
                    "pivot": _vec(at(FM, *pc["pivot"])), "keys": keys}
            if pc["show"]:
                node["show"] = pc["show"]
            nodes.append(node)
        RIG[rig] = {"nodes": nodes, "rest": 1.0, "track": "deploy", "barrel_dir": _vec(AXIS)}


def define(part):
    """Regista as peças do HÉLIO v4 (helio7_*) e do HÉLIO POENTE (helio7x_*) e escreve os rigs
    (RIG["helio7"], a espada; RIG["helio7x"], a lança). O braço fixo do POENTE é o do HÉLIO com a
    rodela do poente no lugar do escudo, com o nome dele, porque o jogo escolhe o rig pelo nome do
    braço."""
    part("helio7_head")(helio_helm)
    part("helio7_torso")(helio_torso)
    part("helio7_shoulders")(helio_shoulders)
    part("helio7_wings")(helio_wings)
    part("helio7_arm")(helio_arms)
    part("helio7_leg_l")(lambda p: helio_leg(p, -1))
    part("helio7_leg_r")(lambda p: helio_leg(p, 1))
    part("helio7x_torso")(lambda p: helio_torso(p, poente=True))
    part("helio7x_extra")(poente_extra)
    part("helio7x_hat")(poente_hat)
    part("helio7x_arm")(lambda p: helio_arms(p, poente=True))
    for pc in PIECES:
        part(pc["fn"].__name__)(pc["fn"])
    write_rigs()
