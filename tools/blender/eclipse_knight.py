"""ECLIPSE v4: o cavaleiro negro, o rival do HÉLIO (o eclipse contra o sol), com o mesmo tratamento.

Importado por mech_kit.define_parts (que lhe passa `part`), depois do helio_knight. Coordenadas do
Godot, no espaço do corpo: Y para cima, frente em -Z, direita em +X.

O peito é o do ECLIPSE de sempre (eclipse_mech.eclipse16_torso, copiado tal e qual para
eclipse7_torso): o tronco em V com os peitorais e os abdominais em placas, o núcleo do eclipse no
esterno, os trapézios, as chaminés às costas e a cintura; só a bacia muda, com as rótulas das
ancas mais para dentro, porque as pernas novas andam mais juntas. O resto é novo, de cavaleiro
negro:
- o elmo fechado: a fenda vermelha dos olhos sob o sobrolho em V, a viseira de prata em bico com
  as frestas de respirar e a aresta com néon roxo;
- às costas (eclipse7_back), a capa negra rasgada com a orla acesa a roxo, presa à barra de prata
  com os fechos do eclipse, e o eclipse grande ao meio;
- as ombreiras em três lâminas, com a aba alta em bico do lado do pescoço, três espigões e o
  eclipse (o disco negro com a coroa roxa acesa);
- braços de cavaleiro: o braçal, a cotoveleira em bico com o espigão para trás e o antebraço
  esquerdo com a manopla; a mão direita transforma-se na espada grande (rig "eclipse7");
- pernas compridas de placas angulosas: o coxote em quilha com as escarcelas, a joelheira com o
  espigão, a greva em quilha com o néon e o sapato de lâminas com a biqueira em ponta.

A espada grande (o cano do jogo), como a Espada Solar do HÉLIO: calmo, o antebraço desce e a mão
sai pelo anel do eclipse, à boca do braçal; a lutar, o antebraço levanta-se, a mão fecha-se e
dobra-se para baixo do braçal, a lâmina negra e larga, com os gumes de prata e o néon roxo ao
meio, sai de dentro do braçal em quatro troços que se encaixam e as seis labaredas da coroa abrem
à volta do anel.
"""
import math

from mathutils import Matrix, Vector

import mech_kit as mk
from mech_kit import (at, axis_frame, bolts, cable, cyl_panel, frame, hinge, lathe, mbox, mring, mtube, piston, rod, screw,
                      sphere_panel, sub)
from mech_cast import arc_tube, ball, extruded, profile_radius, rev_panel, rev_point, scaled
from mech_parts import T, neck, shoulder, waist
from bit_arms import real_hand
from gancho_pirate import zone
from helio_knight import SPHERE, crest, edge, ellip_patch, fan, slab

HIP = Vector((0.18, 0.86, 0.0))    # as ancas: mais juntas do que no ECLIPSE de sempre (0,24)
GROUND = -HIP.y
KNEE_Y = -0.4                       # no espaço da perna (anca na origem)
ANKLE_Y = -0.74
TOE_Y = GROUND + 0.024
TOE_Z = -0.14
SHOULDER_Y = 1.6                    # como no tronco (os trapézios descem até lá)
PIN_X = 0.4155                      # o pino do ombro (mech_parts.shoulder com o suporte a 0,3)
HEAD_C = Vector((0.0, 1.88, 0.0))   # o elmo assenta no pescoço do tronco (até 1,74 m)
HR = (0.15, 0.17, 0.16)
SLIT = (0.17, 0.045)                # a fenda dos olhos (o ecrã)
ELBOW_L = Vector((-0.52, 1.17, 0.02))
WRIST_L = Vector((-0.56, 0.87, -0.08))
ELBOW_R = Vector((0.52, 1.2, -0.02))
MUZZLE = Vector((0.5, 1.04, -1.68))  # a ponta da espada grande: a boca do tiro


def ring_bolt(p, m, r=0.04):
    """O eixo de uma junta com o eclipse: o disco negro, a coroa roxa acesa e o aro de prata (`m`
    com o Y local a sair da junta)."""
    mtube(p, "trim", m, r, 0.014, 18, bevel=0.003)
    mtube(p, "dark", sub(m, 0, 0.006, 0), r * 0.78, 0.012, 18)
    mring(p, "glow", sub(m, 0, 0.012, 0), r * 0.84, r * 0.1, 18, 4)


def cone(p, role, base, direction, radius, length, detail=10):
    """Um espigão: cone de `radius` na base, ao longo de `direction`."""
    lathe(p, role, frame(base, direction), [(0.0, -0.01), (radius, -0.01), (radius * 0.85, length * 0.18), (0.0, length)], detail)


def prism(p, role, top, bottom, thickness, skip=()):
    """Uma armadura em prisma: chapas entre dois anéis de pontos (cima e baixo, pela mesma
    ordem), uma por lado, menos os lados em `skip`."""
    n = len(top)
    for i in range(n):
        if i in skip:
            continue
        j = (i + 1) % n
        slab(p, role, [top[i], top[j], bottom[j], bottom[i]], thickness)


# ======================================================================================
# O elmo do cavaleiro negro
# ======================================================================================
def brow(lon):
    """A borda de baixo da testa: um V zangado, mais baixo ao meio, por cima da fenda."""
    return 7.0 + 17.0 * min(1.0, abs(lon + 90.0) / 48.0)


def chin(lon):
    """A borda de baixo da viseira: desce em bico até ao queixo."""
    return -42.0 - 24.0 * max(0.0, 1.0 - abs(lon + 90.0) / 55.0)


def on_helm(lon, lat, lift=0.0):
    c = HEAD_C
    rx, ry, rz = (r + lift for r in HR)
    lo, la = math.radians(lon), math.radians(lat)
    return Vector((c.x + rx * math.cos(la) * math.cos(lo), c.y + ry * math.sin(la), c.z + rz * math.cos(la) * math.sin(lo)))


def eclipse_helm(p):
    """O elmo fechado: a cúpula com o sobrolho em V debruado a prata, a fenda vermelha dos olhos, a
    viseira de prata em bico com a aresta e as frestas, a cinta da nuca e das faces, a aresta de
    prata com néon roxo da testa à nuca, as lâminas de prata das faces e a do queixo."""
    c = HEAD_C
    rx, ry, rz = HR
    mk.HEADS["eclipse7_head"] = {"top": round(c.y + ry + 0.05, 3), "center": round(c.y, 3), "aspect": round(SLIT[0] / SLIT[1], 3)}
    lathe(p, "dark", scaled((c.x, c.y, c.z + 0.012), rx - 0.02, ry - 0.02, rz - 0.045), SPHERE, 22)
    p.screen((c.x, c.y - 0.006, c.z - rz + 0.034), SLIT, bulge=0.006)
    ellip_patch(p, "shell", c, HR, (-180, 180), brow, lambda lon: 90.0, 0.024, (32, 7))
    ellip_patch(p, "trim", c, HR, (-162, -18), lambda lon: brow(lon) - 1.0, lambda lon: brow(lon) + 5.0, 0.016, (28, 1), lift=0.006)
    # A viseira de prata em bico, à frente, por baixo da fenda: a aresta ao meio e as frestas.
    big = tuple(r + 0.004 for r in HR)
    ellip_patch(p, "trim", c, big, (-165, -15), chin, lambda lon: -9.0, 0.022, (28, 6))
    crest(p, c, ry + 0.004, rz + 0.004, -64, -12, lambda t: 0.01 + 0.016 * t, thick=0.018, n=6, role="trim", neon=False)
    for side in (-1, 1):
        for k in range(3):
            lon = -90.0 + side * (16.0 + 11.0 * k)
            slab(p, "dark", [on_helm(lon - 2.5, -22, 0.008), on_helm(lon + 2.5, -22, 0.008), on_helm(lon + 2.5, -38, 0.008),
                             on_helm(lon - 2.5, -38, 0.008)], 0.008)
    # A cinta das faces e da nuca, debruada em baixo.
    ellip_patch(p, "shell", c, tuple(r + 0.008 for r in HR), (-17, 197), lambda lon: -52.0, lambda lon: 26.0, 0.022, (26, 6))
    ellip_patch(p, "trim", c, tuple(r + 0.012 for r in HR), (-15, 195), lambda lon: -55.0, lambda lon: -49.0, 0.016, (26, 1))
    # A aresta de prata, com o néon roxo, da testa à nuca, e as luzes roxas das têmporas.
    crest(p, c, ry, rz, 24, 160, lambda t: 0.016 + 0.018 * math.sin(math.pi * t), thick=0.024, n=12, role="trim", neon=True)
    for s in (-1, 1):
        mbox(p, "glow", T(s * (rx + 0.004), c.y - 0.03, c.z - 0.035), (0.008, 0.04, 0.02), 0.003, 1)
    # As lâminas das faces: três de prata em cada lado, em camadas, deitadas para trás e para
    # baixo (nada sobe), e a do queixo, a apontar para baixo e para a frente.
    blade = [(-0.02, 0.0), (0.02, 0.0), (0.016, 0.05), (0.006, 0.1), (0.0, 0.13)]
    for side in (-1, 1):
        for k, (lat, ln) in enumerate(((-6.0, 1.0), (-22.0, 1.12), (-38.0, 0.96))):
            lon = -150.0 + 6.0 * k if side < 0 else -30.0 - 6.0 * k
            base = on_helm(lon, lat, 0.03)
            n = (on_helm(lon, lat, 0.05) - on_helm(lon, lat, 0.0)).normalized()
            d = Vector((side * 0.25, -0.35 - 0.15 * k, 1.0))
            d = (d - n * d.dot(n)).normalized()            # ao longo da face do elmo
            m = frame(base, d, front=n)
            pts = [(x, y * ln) for x, y in blade]
            extruded(p, "trim", m, pts, 0.012)
            rod(p, "glow", at(m, 0, 0.012, 0.007), at(m, 0, 0.085 * ln, 0.007), 0.0035, 6)
    m = frame(on_helm(-90, -62, 0.02), (0.0, -0.5, -0.85), front=(1, 0, 0))
    extruded(p, "trim", m, [(x * 0.9, y * 0.55) for x, y in blade], 0.014)


# ======================================================================================
# A coroa do eclipse (o chapéu, na junta da cabeça): atrás do elmo e mais alta, o disco negro com
# a coroa roxa acesa, o aro de prata e os espigões curtos à volta, só por cima (nada aponta para as
# chaminés e a capa, por baixo); presa à nuca por um braço curto. O RUBRO troca-a pela dele.
# ======================================================================================
CROWN_C = Vector((0.0, 1.98, 0.24))


def eclipse_crown(p):
    m = T(*CROWN_C) @ Matrix.Rotation(math.radians(90), 4, "X")
    R = 0.19
    lathe(p, "dark", m, [(0.0, -0.012), (R, -0.012), (R, 0.012), (0.0, 0.012)], 40)
    mring(p, "glow", m, R + 0.016, 0.014, 48, 5)
    mring(p, "trim", m, R + 0.04, 0.01, 48, 5)
    mring(p, "glow", sub(m, 0, -0.014, 0), R * 0.55, 0.006, 32, 4)
    for k in range(11):
        a = math.radians(-40 + k * 26)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        cone(p, "trim", CROWN_C + d * (R + 0.042), d, 0.017, 0.085 if k % 2 == 0 else 0.055, 8)
    back = HEAD_C.z + HR[2] - 0.03
    rod(p, "dark", (0.0, HEAD_C.y + 0.04, back), (0.0, CROWN_C.y - 0.03, CROWN_C.z - 0.012), 0.028, 10)
    mring(p, "trim", frame((0.0, HEAD_C.y + 0.04, back + 0.02), (0.0, 0.3, 1.0)), 0.032, 0.008, 12, 4)


# ======================================================================================
# O peito do ECLIPSE de sempre (eclipse_mech.eclipse16_torso, igual), com a bacia ajustada às
# pernas novas, mais juntas. (Copiado, e não importado: o eclipse_mech importa o robot_kit, e o
# kit não pode ser importado outra vez enquanto se constrói.)
# ======================================================================================
CHEST = Vector((0.0, 1.42, 0.02))
FLAT = 0.78
TRUNK = [(-0.32, 0.15), (-0.24, 0.16), (-0.18, 0.175), (-0.08, 0.22), (0.02, 0.28), (0.1, 0.31), (0.17, 0.305), (0.22, 0.26), (0.26, 0.17)]
NECK_TOP = 1.74                    # (no eclipse_mech: HEAD.y - HEAD_RADII[1] + 0.02)
HIPS = [(-0.09, 0.15), (-0.04, 0.19), (0.02, 0.205), (0.07, 0.19), (0.1, 0.16)]


def front_z(y):
    """A frente do tronco a uma altura acima do centro do peito."""
    return CHEST.z - profile_radius(TRUNK, y) * FLAT


def eclipse_torso(p):
    c = CHEST
    flat = T(*CHEST) @ Matrix.Diagonal((1.0, 1.0, FLAT, 1.0))
    bottom, top = TRUNK[0][0], TRUNK[-1][0]
    neck(p, c.y + top - 0.005, NECK_TOP, 0.07, 0.0, plate=(0.22, 0.2))
    lathe(p, "dark", flat, [(0.0, bottom)] + [(r - 0.035, y) for y, r in TRUNK] + [(0.0, top)], 28)
    # Peitorais, abdominais em duas filas, flancos e costas.
    for lon in ((-152, -95), (-85, -28)):
        rev_panel(p, "shell", flat, TRUNK, (-0.01, 0.24), lon, 0.04, (10, 8), gap=0.014)
    for yr in ((-0.31, -0.2), (-0.195, -0.105), (-0.1, -0.015)):
        for lon in ((-128, -91), (-89, -52)):
            rev_panel(p, "shell", flat, TRUNK, yr, lon, 0.032, (6, 4), gap=0.014)
    for lon in ((-24, 24), (156, 204)):
        rev_panel(p, "trim", flat, TRUNK, (-0.26, 0.16), lon, 0.03, (6, 6), gap=0.014)
    rev_panel(p, "shell", flat, TRUNK, (-0.3, 0.24), (30, 150), 0.034, (10, 8), gap=0.014)
    mring(p, "trim", sub(flat, 0, bottom + 0.025, 0), profile_radius(TRUNK, bottom + 0.025) + 0.004, 0.016, 28, 5)
    mring(p, "trim", sub(flat, 0, top - 0.03, 0), profile_radius(TRUNK, top - 0.03) + 0.004, 0.014, 28, 5)
    # Riscos acesos por baixo dos peitorais.
    for side in (-1, 1):
        q, n = rev_point(c, TRUNK, FLAT, -90 + side * 34, -0.02)
        mbox(p, "glow", frame(q, n, front=(0, 1, 0)), (0.1, 0.006, 0.012), 0.002, 1)
    # O núcleo do eclipse no esterno: o anel de parafusos, a coroa roxa e o disco negro.
    core = axis_frame((0, c.y + 0.11, front_z(0.11) + 0.015), "-z")
    mtube(p, "metal", core, 0.085, 0.03, 24)
    bolts(p, sub(core, 0, 0.015, 0), 0.074, 8, size=0.009, phase=0.2)
    mring(p, "glow", sub(core, 0, 0.02, 0), 0.056, 0.011, 24, 5)
    mtube(p, "dark", sub(core, 0, 0.028, 0), 0.05, 0.014, 20)
    # Os trapézios dos dois lados do pescoço, a descer para as ombreiras.
    for side in (-1, 1):
        trap = sub(T(side * 0.17, c.y + top - 0.02, 0.04), rot=(0, 0, -side * 24))
        mbox(p, "shell", trap, (0.2, 0.08, 0.24), 0.035)
        screw(p, sub(trap, 0, 0.042, 0), side * 0.05, 0.08)
        screw(p, sub(trap, 0, 0.042, 0), side * 0.05, -0.08)
    # Costas: as duas chaminés acesas por dentro.
    for u in (-1, 1):
        stack = T(u * 0.12, c.y + 0.16, 0.25)
        mtube(p, "dark", stack, 0.048, 0.3, 14, bevel=0.006)
        mring(p, "metal", sub(stack, 0, 0.15, 0), 0.048, 0.01, 14, 4)
        mtube(p, "glow", sub(stack, 0, 0.14, 0), 0.034, 0.02, 12)
        bolts(p, sub(stack, 0, -0.12, 0), 0.056, 4, size=0.009)
    waist(p, 0.97, c.y + bottom + 0.02, 0.12)
    eclipse_hips(p)
    for side in (-1, 1):
        cable(p, [(side * 0.24, c.y + 0.2, 0.18), (side * 0.36, c.y + 0.22, 0.17), (side * 0.43, c.y + 0.04, 0.1)], 0.011)
    eclipse_belt(p)
    eclipse_tabard(p)


def chain(p, pts, link=0.017, role="metal", closed=False):
    """Uma corrente pelos pontos `pts`: elos de `link` de comprido, cada um de pé e o seguinte
    deitado, ao longo do caminho."""
    path = [Vector(q) for q in pts] + ([Vector(pts[0])] if closed else [])
    lengths = [(b - a).length for a, b in zip(path, path[1:])]
    total = sum(lengths)
    n = max(2, int(total / (link * 0.78)))

    def point(s):
        for k, (a, b, ln) in enumerate(zip(path, path[1:], lengths)):
            if s <= ln or k == len(lengths) - 1:
                t = min(max(s / ln, 0.0), 1.0) if ln > 0 else 0.0
                return a.lerp(b, t), (b - a).normalized()
            s -= ln
        return path[-1], (path[-1] - path[-2]).normalized()
    for i in range(n if closed else n + 1):
        q, d = point(total * i / n)
        side = d.cross(Vector((0, 1, 0)))
        if side.length < 1e-3:
            side = Vector((1, 0, 0))
        side.normalize()
        axis = side if i % 2 == 0 else d.cross(side).normalized()
        m = frame(q, axis, front=d) @ Matrix.Diagonal((1.0, 1.0, 1.5, 1.0))
        mring(p, role, m, link * 0.34, link * 0.14, 10, 4)


def catenary(a, b, sag, n=10):
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, i / n) - Vector((0.0, sag * 4.0 * (i / n) * (1.0 - i / n), 0.0)) for i in range(n + 1)]


BELT_Y = 0.995


def eclipse_belt(p):
    """O cinto largo por cima da bacia, com a fivela do eclipse à frente e a corrente de prata em
    grinalda de uma anca à outra, por cima do tabardo."""
    m = T(0, BELT_Y, 0.0) @ Matrix.Diagonal((1.0, 1.0, 0.85, 1.0))
    r = profile_radius(HIPS, BELT_Y - 0.9) + 0.016
    lathe(p, "dark", m, [(r - 0.014, -0.024), (r + 0.004, -0.024), (r + 0.004, 0.024), (r - 0.014, 0.024)], 28)
    for v in (-0.024, 0.024):
        mring(p, "trim", sub(m, 0, v, 0), r + 0.004, 0.006, 28, 4)
    front = -(r + 0.004) * 0.85
    ring_bolt(p, frame((0.0, BELT_Y, front - 0.004), (0, 0, -1)), 0.05)
    for side in (-1, 1):
        mbox(p, "metal", T(side * 0.11, BELT_Y, front * 0.92), (0.02, 0.05, 0.016), 0.004, 1)
    chain(p, catenary((-0.12, BELT_Y - 0.018, front * 0.9 - 0.012), (0.12, BELT_Y - 0.018, front * 0.9 - 0.012), 0.075), closed=False)


TABARD_TOP = BELT_Y - 0.03
TABARD_ROWS, TABARD_COLS = 7, 4


def tabard_point(i, j):
    """O ponto (coluna i, fila j) do tabardo: preso ao cinto, a sair por cima da bacia e a cair
    direito até aos joelhos, estreito (as coxas passam dos lados), a ponta rasgada em bico."""
    u = i / TABARD_COLS * 2.0 - 1.0
    v = j / TABARD_ROWS
    bottom = 0.5 - 0.05 * (1.0 - abs(u)) + (0.015 if i % 2 else 0.0)
    y = TABARD_TOP + (bottom - TABARD_TOP) * v
    half = 0.062 + 0.012 * v
    z = -0.165 - 0.1 * min(1.0, v * 7.0) - 0.01 * v + 0.008 * u * u     # sai por cima da barriga da bacia
    return Vector((u * half, y, z))


def eclipse_tabard(p):
    """O tabardo negro à frente: o pano estreito, a orla de prata dos lados, a barra roxa acesa na
    ponta rasgada, a faixa da equipa em cima e o eclipse ao meio."""
    for i in range(TABARD_COLS):
        for j in range(TABARD_ROWS):
            slab(p, "dark", [tabard_point(i, j), tabard_point(i + 1, j), tabard_point(i + 1, j + 1), tabard_point(i, j + 1)], 0.01)
    for i in (0, TABARD_COLS):
        edge(p, "trim", [tabard_point(i, j) + Vector((0, 0, -0.004)) for j in range(TABARD_ROWS + 1)], 0.006)
    edge(p, "glow", [tabard_point(i, TABARD_ROWS) + Vector((0, 0.006, -0.006)) for i in range(TABARD_COLS + 1)], 0.006)
    a, b = tabard_point(0, 1), tabard_point(TABARD_COLS, 1)
    mbox(p, "team", T(0.0, a.y + 0.012, min(a.z, b.z) - 0.01), (0.11, 0.018, 0.006), 0.002, 1)
    mid = tabard_point(TABARD_COLS // 2, 4)
    ring_bolt(p, frame(mid + Vector((0, 0, -0.012)), (0, 0, -1)), 0.046)


def eclipse_hips(p):
    """A bacia torneada como o tronco (o miolo escuro, as chapas da frente e de trás, a cinta de
    prata) e as rótulas das ancas aparafusadas dos lados, agora mais para dentro, com os eixos
    até às pernas."""
    m = T(0, 0.9, 0.0) @ Matrix.Diagonal((1.0, 1.0, 0.85, 1.0))
    lathe(p, "dark", m, [(0.0, HIPS[0][0])] + [(r - 0.03, y) for y, r in HIPS] + [(0.0, HIPS[-1][0])], 24)
    rev_panel(p, "shell", m, HIPS, (-0.09, 0.09), (-140, -40), 0.034, (10, 6), gap=0.012)
    rev_panel(p, "shell", m, HIPS, (-0.09, 0.09), (40, 140), 0.034, (10, 6), gap=0.012)
    mring(p, "trim", sub(m, 0, 0.085, 0), profile_radius(HIPS, 0.085) + 0.004, 0.014, 24, 5)
    q, n = rev_point(Vector((0, 0.9, 0.0)), HIPS, 0.85, -90, 0.01)
    mbox(p, "team", frame(q, n, front=(0, 1, 0)), (0.1, 0.006, 0.024), 0.003, 1)
    x0 = HIP.x - 0.06
    for side in (-1, 1):
        house = axis_frame((side * x0, HIP.y, 0.0), "x" if side > 0 else "-x")
        mtube(p, "dark", house, 0.09, 0.04, 20, bevel=0.006)
        mring(p, "trim", sub(house, 0, 0.02, 0), 0.09, 0.012, 20, 4)
        bolts(p, sub(house, 0, 0.022, 0), 0.072, 6, size=0.01)
        mtube(p, "metal", sub(house, 0, 0.02 + (HIP.x - x0) / 2 + 0.03, 0), 0.04, HIP.x - x0 + 0.07, 12)


# ======================================================================================
# As costas: a capa negra rasgada e o eclipse
# ======================================================================================
CAPE_TOP, CAPE_W = 1.6, (0.26, 0.37)
CAPE_BOTTOM = [0.66, 0.6, 0.7, 0.62, 0.56, 0.64, 0.58, 0.69, 0.6, 0.67, 0.63]   # a orla rasgada
CAPE_COLS, CAPE_ROWS = 10, 8


def cape_point(i, j):
    """O ponto (coluna i, fila j) da capa: presa em cima, por trás das chaminés, a abrir para
    baixo, curva às costas e com pregas que crescem para baixo."""
    u = i / CAPE_COLS
    v = j / CAPE_ROWS
    y = CAPE_TOP + (CAPE_BOTTOM[i] - CAPE_TOP) * v
    half = CAPE_W[0] + (CAPE_W[1] - CAPE_W[0]) * v
    x = (u * 2 - 1) * half
    z = 0.33 + 0.05 * (1 - (u * 2 - 1) ** 2) + 0.05 * v + 0.018 * math.sin(u * math.pi * 6) * v
    return Vector((x, y, z))


def eclipse_back(p):
    """A capa negra rasgada, presa à barra de prata com os dois fechos do eclipse e com tiras às
    ombreiras, a orla rasgada acesa a roxo e os lados debruados a prata; ao meio, o eclipse
    grande: o disco negro, a coroa roxa, o aro de prata e oito labaredas."""
    for i in range(CAPE_COLS):
        for j in range(CAPE_ROWS):
            slab(p, "dark", [cape_point(i, j), cape_point(i + 1, j), cape_point(i + 1, j + 1), cape_point(i, j + 1)], 0.012)
    edge(p, "glow", [cape_point(i, CAPE_ROWS) + Vector((0, 0, 0.004)) for i in range(CAPE_COLS + 1)], 0.007)
    for i in (0, CAPE_COLS):
        edge(p, "trim", [cape_point(i, j) for j in range(CAPE_ROWS + 1)], 0.007)
    edge(p, "trim", [cape_point(i, 0) + Vector((0, 0.008, 0)) for i in range(CAPE_COLS + 1)], 0.015)
    for i, s in ((0, -1), (CAPE_COLS, 1)):
        q = cape_point(i, 0) + Vector((0, 0.008, 0))
        ring_bolt(p, frame(q + Vector((0, 0, 0.012)), (0, 0, 1)), 0.042)
        rod(p, "dark", q, (s * 0.33, SHOULDER_Y + 0.02, 0.12), 0.012, 8)
    # O eclipse grande ao meio da capa.
    j = (CAPE_TOP - 1.22) / (CAPE_TOP - CAPE_BOTTOM[CAPE_COLS // 2]) * CAPE_ROWS
    centre = cape_point(CAPE_COLS // 2, 0).lerp(cape_point(CAPE_COLS // 2, CAPE_ROWS), j / CAPE_ROWS) + Vector((0, 0, 0.01))
    em = frame(centre, (0, 0, 1))
    mtube(p, "dark", em, 0.11, 0.014, 28)
    mring(p, "trim", sub(em, 0, 0.006, 0), 0.132, 0.01, 28, 4)
    mring(p, "glow", sub(em, 0, 0.012, 0), 0.118, 0.01, 28, 4)
    face = sub(em, 0, 0.012, 0, rot=(-90, 0, 0))       # XY local no plano da capa
    for k in range(8):
        a = math.radians(22.5 + k * 45)
        ca, sa = math.cos(a), math.sin(a)
        r0, r1, h = 0.14, 0.22 if k % 2 == 0 else 0.185, 0.02
        for role, grow, z in (("metal", 1.0, 0.0), ("glow", 0.45, 0.005)):
            pts = [(r0 * ca - h * grow * sa, r0 * sa + h * grow * ca), (r1 * (0.95 if grow < 1 else 1.0) * ca, r1 * (0.95 if grow < 1 else 1.0) * sa),
                   (r0 * ca + h * grow * sa, r0 * sa - h * grow * ca)]
            extruded(p, role, sub(face, 0, 0, z), pts, 0.01 if role == "metal" else 0.004)


# ======================================================================================
# Os ombros: juntas e ombreiras em três lâminas, aba alta em bico, espigões e o eclipse
# ======================================================================================
def pauldron(p, side, drum):
    c = Vector((drum.x + side * 0.025, SHOULDER_Y + 0.035, 0.01))
    lon = (-112, 112) if side > 0 else (68, 292)
    for lat, r in (((42, 90), 0.205), ((14, 46), 0.2), ((-16, 18), 0.195)):
        sphere_panel(p, "shell", T(*c), r, lat, lon, 0.026, (16, 5))
        sphere_panel(p, "trim", T(*c), r + 0.004, (lat[0], lat[0] + 5), lon, 0.016, (16, 1))
    mbox(p, "team", T(c.x, c.y + 0.207, c.z), (0.05, 0.008, 0.14), 0.003, 1)
    # O eclipse na lâmina do meio, por fora: o disco negro, a coroa roxa e o aro de prata.
    a = math.radians(28)
    normal = Vector((side * math.cos(a), math.sin(a), 0.0))
    ring_bolt(p, frame(c + normal * 0.196, normal), 0.075)
    # A aba alta em bico, do lado do pescoço, com o néon no cimo.
    guard = T(side * 0.33, 0.0, 0.0) @ Matrix.Rotation(math.radians(90), 4, "Y")
    s = SHOULDER_Y
    pts = [(0.11, s + 0.1), (0.11, s + 0.17), (0.035, s + 0.31), (-0.04, s + 0.24), (-0.12, s + 0.17), (-0.12, s + 0.1)]
    extruded(p, "trim", guard, pts, 0.024)
    for q0, q1 in zip(pts[1:5], pts[2:6]):
        rod(p, "glow", at(guard, q0[0], q0[1] + 0.008, 0), at(guard, q1[0], q1[1] + 0.008, 0), 0.007, 6)
    # Três espigões de prata, deitados para fora e para trás.
    for lo, la, ln in ((-38, 62, 0.16), (10, 64, 0.22), (58, 58, 0.16)):
        l_ = math.radians(lo if side > 0 else 180 - lo)
        a_ = math.radians(la)
        u = Vector((math.cos(a_) * math.cos(l_), math.sin(a_), math.cos(a_) * math.sin(l_)))
        base = c + u * 0.2
        d = (u + Vector((0.0, 0.5, 0.3))).normalized()
        cone(p, "trim", base, d, 0.036, ln)
        mring(p, "glow", frame(base + d * 0.016, d), 0.033, 0.007, 12, 4)


def eclipse_shoulders(p):
    for side in (-1, 1):
        pin, drum = shoulder(p, side, 0.3, SHOULDER_Y, 0.01, 0.11, 0.09, 0.08, "dark")
        pauldron(p, side, drum)


# ======================================================================================
# Os braços: de cima os dois, o esquerdo com a manopla; o direito é do rig (a espada grande)
# ======================================================================================
def dark_upper_arm(p, side, pin, elbow):
    mtube(p, "dark", axis_frame(pin, "z"), 0.036, 0.09, 12)
    rod(p, "dark", pin, elbow + Vector((0, 0.05, 0)), 0.04, 10)
    axis = (elbow - pin).normalized()
    m = frame(pin.lerp(elbow, 0.5), axis, front=(0, 0, -1))
    lon = (-140, 140) if side > 0 else (40, 320)
    cyl_panel(p, "shell", m, 0.09, 0.22, lon, 0.022, (14, 1), radius_top=0.08)
    for v, r in ((-0.11, 0.094), (0.11, 0.084)):
        cyl_panel(p, "trim", sub(m, 0, v, 0), r, 0.016, lon, 0.014, (14, 1))
    piston(p, pin + Vector((0, -0.05, -0.08)), elbow + Vector((0, 0.08, -0.08)), 0.014)
    # O cotovelo: a dobradiça, a cotoveleira em bico com o espigão para trás e o eclipse no eixo.
    hinge(p, T(*elbow), 0.08, 0.05, fork_len=0.1)
    sphere_panel(p, "shell", T(elbow.x, elbow.y, elbow.z + 0.01), 0.078, (-40, 55), (20, 160), 0.02, (10, 6))
    sphere_panel(p, "trim", T(elbow.x, elbow.y, elbow.z + 0.01), 0.081, (-43, -36), (22, 158), 0.012, (10, 1))
    cone(p, "trim", elbow + Vector((side * 0.02, -0.01, 0.07)), Vector((side * 0.3, -0.35, 1.0)), 0.026, 0.13)
    ring_bolt(p, axis_frame((elbow.x + side * 0.088, elbow.y, elbow.z), "x" if side > 0 else "-x"), 0.034)


def left_forearm(p):
    """O antebraço esquerdo: braçal de placas com a aresta de prata por fora, o punho largo com
    três espigões para trás, o pulso e a manopla de cinco dedos."""
    e, wr = ELBOW_L, WRIST_L
    m = frame(e, wr - e, front=(0.25, 0, -1))
    length = (wr - e).length
    mtube(p, "dark", sub(m, 0, length * 0.5, 0), 0.05, length, 12)
    cyl_panel(p, "shell", sub(m, 0, length * 0.46, 0), 0.092, length * 0.64, (-180, 180), 0.022, (16, 1), radius_top=0.078)
    cyl_panel(p, "trim", sub(m, 0, length * 0.15, 0), 0.096, 0.016, (-180, 180), 0.014, (16, 1))
    slab(p, "trim", [at(m, -0.094, length * 0.18, 0.02), at(m, -0.094, length * 0.18, -0.02), at(m, -0.082, length * 0.74, -0.014),
                     at(m, -0.082, length * 0.74, 0.014)], 0.012)
    lathe(p, "trim", sub(m, 0, length * 0.78, 0), [(0.07, 0.0), (0.084, 0.0), (0.104, 0.055), (0.098, 0.066), (0.07, 0.055), (0.07, 0.0)], 22)
    for k in range(3):
        a = math.radians(150 + k * 30)
        q = at(m, math.cos(a) * 0.098, length * 0.8, math.sin(a) * 0.098)
        d = (q - at(m, 0, length * 0.8, 0)).normalized() * 0.4 - (m.to_3x3() @ Vector((0, 1, 0))).normalized()
        cone(p, "trim", q, d, 0.016, 0.075, 8)
    # Uma volta de corrente de prata à volta do braçal, um pouco torta.
    s0 = length * 0.5
    chain(p, [at(m, 0.105 * math.cos(math.radians(a)), s0 + 0.028 * math.sin(math.radians(a)), 0.105 * math.sin(math.radians(a)))
              for a in range(0, 360, 15)], closed=True)
    wrist = sub(m, 0, length, 0)
    mring(p, "metal", wrist, 0.048, 0.01, 16, 5)
    mtube(p, "dark", sub(wrist, 0, 0.014, 0), 0.034, 0.03, 12)
    mtube(p, "metal", sub(wrist, 0, 0.026, 0, rot=(0, 0, 90)), 0.012, 0.1, 8)
    real_hand(p, sub(wrist, 0, 0.044, 0, rot=(0, -90, 0)), side=1, pose="relaxed", s=1.42)


def eclipse_arms(p):
    """A peça fixa dos braços: os dois braços de cima e o antebraço esquerdo com a manopla. O
    antebraço direito é do rig: desce quando ele está calmo."""
    for side in (-1, 1):
        pin = Vector((side * PIN_X, SHOULDER_Y - 0.12, 0.01))
        dark_upper_arm(p, side, pin, ELBOW_L if side < 0 else ELBOW_R)
    left_forearm(p)


# ======================================================================================
# A espada grande (rig "eclipse7"): a mão transforma-se nela, como a do HÉLIO na Espada Solar
# ======================================================================================
E_R = ELBOW_R
AXIS = (MUZZLE - E_R).normalized()
REACH = (MUZZLE - E_R).length
FM = frame(E_R, AXIS, front=(0, 1, 0))         # o antebraço direito: u para fora, s ao longo dele, w para cima
RING_S = 0.44                                   # o anel do eclipse, à boca do braçal
WRIST_H = (0.0, 0.475, 0.0)                     # o pulso da mão, no furo do anel
# Os quatro troços da lâmina: início, fim, largura atrás, largura à frente (0 = a ponta),
# espessura do miolo negro (os gumes de prata são mais finos e mais largos; cada troço cabe no de trás).
BLADES = ((0.47, 0.79, 0.2, 0.19, 0.03),
          (0.76, 1.08, 0.18, 0.17, 0.026),
          (1.05, 1.37, 0.16, 0.15, 0.022),
          (1.34, REACH, 0.14, 0.0, 0.018))
FLARES = (0, 60, 120, 180, 240, 300)            # as labaredas da coroa (graus, de +u para +w)
PIECES = []
RIG = {}


def _vec(v):
    return [round(float(c), 5) for c in v]


def F(u, s, w, rot=(0, 0, 0)):
    return sub(FM, u, s, w, rot=rot)


def K(t, off=(0.0, 0.0, 0.0), axis=(1.0, 0.0, 0.0), deg=0.0):
    return (t, off, axis, deg)


def piece(name, parent, pivot, keys, show=None, rig="eclipse7"):
    def register(fn):
        PIECES.append({"fn": fn, "name": name, "parent": parent, "pivot": pivot, "keys": keys, "show": show, "rig": rig})
        return fn
    return register


HAND_KEYS = [K(0.0), K(0.1), K(0.2, (0, 0.05, -0.02), deg=-90.0), K(0.3, (0, 0.05, -0.21), deg=-90.0),
             K(0.4, (0, -0.13, -0.21), deg=-180.0), K(0.46, (0, -0.14, -0.21), deg=-180.0)]


def right_vambrace(p):
    """O braçal direito: largo e fechado (a lâmina grande recolhe lá dentro), com a crista de
    prata e o néon por cima, o anel do eclipse à boca (a lâmina e o pulso saem pelo furo) e, por
    baixo, as calhas onde corre a mão dobrada."""
    mbox(p, "dark", F(0, 0.03, 0), (0.08, 0.09, 0.09), 0.012, 1)
    lathe(p, "shell", FM, [(0.0, 0.07), (0.1, 0.08), (0.128, 0.15), (0.132, 0.33), (0.12, 0.43), (0.0, 0.44)], 26)
    for v in (0.16, 0.38):
        mring(p, "trim", F(0, v, 0), 0.132, 0.012, 26, 5)
    slab(p, "trim", [at(FM, 0, 0.14, 0.13), at(FM, 0, 0.4, 0.126), at(FM, 0, 0.36, 0.172), at(FM, 0, 0.18, 0.168)], 0.016)
    rod(p, "glow", at(FM, 0, 0.19, 0.17), at(FM, 0, 0.35, 0.174), 0.005, 6)
    ring = F(0, RING_S, 0)
    lathe(p, "dark", ring, [(0.105, 0.0), (0.15, 0.0), (0.15, 0.026), (0.105, 0.026), (0.105, 0.0)], 32)
    mring(p, "trim", F(0, RING_S + 0.006, 0), 0.158, 0.01, 32, 4)
    mring(p, "glow", F(0, RING_S + 0.024, 0), 0.132, 0.008, 32, 4)
    for su in (-1, 1):
        rod(p, "metal", at(FM, su * 0.04, 0.17, -0.134), at(FM, su * 0.04, 0.42, -0.124), 0.007, 8)
    mbox(p, "dark", F(0, 0.3, -0.131), (0.06, 0.25, 0.012), 0.003, 1)


def _right_hand(p, pose):
    wrist = F(*WRIST_H)
    mtube(p, "dark", wrist, 0.034, 0.04, 12)
    mring(p, "metal", sub(wrist, 0, 0.022, 0), 0.036, 0.008, 14, 4)
    mtube(p, "metal", sub(wrist, 0, 0.028, 0, rot=(0, 0, 90)), 0.011, 0.09, 8)
    real_hand(p, sub(wrist, 0, 0.036, 0, rot=(0, 90, 0)), side=-1, pose=pose, s=1.42)


def blade_segment(p, i):
    """Um troço da lâmina grande, de pé: os gumes de prata (o contorno), o miolo negro mais grosso,
    o néon roxo ao meio nas duas faces e, à frente, a cinta que tranca o troço seguinte (o da
    ponta acaba em bico)."""
    s0, s1, w0, w1, t = BLADES[i]
    plane = FM @ Matrix.Rotation(math.radians(90), 4, "Y")     # XY local = (-w, s); Z local = u
    tip = w1 == 0.0
    mid = s0 + (s1 - s0) * 0.55
    e = 0.012
    if tip:
        rim = [(-w0 / 2, s0), (w0 / 2, s0), (w0 * 0.47, mid), (0.0, s1), (-w0 * 0.47, mid)]
        core = [(-w0 / 2 + e, s0), (w0 / 2 - e, s0), (w0 * 0.47 - e, mid), (0.0, s1 - 0.05), (-w0 * 0.47 + e, mid)]
    else:
        rim = [(-w0 / 2, s0), (w0 / 2, s0), (w1 / 2, s1), (-w1 / 2, s1)]
        core = [(-w0 / 2 + e, s0), (w0 / 2 - e, s0), (w1 / 2 - e, s1), (-w1 / 2 + e, s1)]
    extruded(p, "trim", plane, rim, t * 0.55)
    extruded(p, "dark", plane, core, t)
    end = mid if tip else s1 - 0.03
    for su in (-1, 1):
        mbox(p, "glow", F(su * (t / 2 + 0.0005), (s0 + 0.03 + end) / 2, 0), (0.002, end - s0 - 0.03, 0.016), 0.0008, 1)
    if i == 0:
        mbox(p, "trim", F(0, s1 - 0.014, 0), (0.04, 0.028, 0.204), 0.006, 1)
    elif not tip:
        mbox(p, "trim", F(0, s1 - 0.01, 0), (BLADES[i - 1][4] * 0.55, 0.02, w1 + 0.012), 0.003, 1)


@piece("RForearm", "Arm", (0, 0, 0), [K(0.0, deg=-62.0), K(0.36)])
def eclipse7_rforearm(p):
    right_vambrace(p)


@piece("RHand", "RForearm", WRIST_H, HAND_KEYS, show=[-1.0, 0.1])
def eclipse7_rhand_open(p):
    _right_hand(p, "relaxed")


@piece("RFist", "RForearm", WRIST_H, HAND_KEYS, show=[0.1, 2.0])
def eclipse7_rhand_fist(p):
    _right_hand(p, "fist")


# Os troços saem um a um de dentro do braçal (onde estão uns dentro dos outros) e trancam.
@piece("RBladeA", "RForearm", (0, BLADES[0][0], 0), [K(0.0, (0, -0.37, 0)), K(0.44, (0, -0.37, 0)), K(0.56, (0, 0.006, 0)), K(0.6)])
def eclipse7_rblade_a(p):
    blade_segment(p, 0)


@piece("RBladeB", "RForearm", (0, BLADES[1][0], 0), [K(0.0, (0, -0.66, 0)), K(0.52, (0, -0.66, 0)), K(0.64, (0, 0.006, 0)), K(0.68)])
def eclipse7_rblade_b(p):
    blade_segment(p, 1)


@piece("RBladeC", "RForearm", (0, BLADES[2][0], 0), [K(0.0, (0, -0.95, 0)), K(0.6, (0, -0.95, 0)), K(0.72, (0, 0.006, 0)), K(0.76)])
def eclipse7_rblade_c(p):
    blade_segment(p, 2)


# A ponta é o cano do jogo ("eclipse7_gun"): o tiro sai do bico.
@piece("Gun", "RForearm", (0, BLADES[3][0], 0), [K(0.0, (0, -1.24, 0)), K(0.68, (0, -1.24, 0)), K(0.82, (0, 0.008, 0)), K(0.86)])
def eclipse7_gun(p):
    blade_segment(p, 3)


# As seis labaredas da coroa: deitadas para trás sobre o braçal (calmo), abrem à volta do anel
# quando a ponta tranca.
for _i, _a in enumerate(FLARES):
    _r = math.radians(_a)
    _axis = (-math.sin(_r), 0.0, math.cos(_r))      # a tangente: -90° deita a labareda para trás

    def _flare(p, a=_r):
        c, s_ = math.cos(a), math.sin(a)
        face = F(0, RING_S + 0.03, 0, rot=(90, 0, 0))     # XY local = (u, w); Z local = -s
        for role, r0, r1, h, z in (("dark", 0.15, 0.3, 0.024, 0.0), ("glow", 0.16, 0.27, 0.01, -0.01)):
            extruded(p, role, sub(face, 0, 0, z), [(r0 * c - h * s_, r0 * s_ + h * c), (r1 * c, r1 * s_), (r0 * c + h * s_, r0 * s_ - h * c)],
                     0.014 if role == "dark" else 0.006)
    _flare.__name__ = "eclipse7_rflare%d" % _i
    piece("RFlare%d" % _i, "RForearm", (0.15 * math.cos(_r), RING_S + 0.03, 0.15 * math.sin(_r)),
          [K(0.0, axis=_axis, deg=-90.0), K(0.84, axis=_axis, deg=-90.0), K(0.92, axis=_axis, deg=8.0), K(0.96)])(_flare)


def write_rig():
    """Os nós, pivôs (espaço do corpo) e chaves (deslocamento e quaternião) dos dois rigs: eclipse7
    (a espada grande do ECLIPSE) e eclipse7x (a Foice do Eclipse do RUBRO)."""
    from mathutils import Quaternion
    rot = FM.to_3x3()
    for rig in ("eclipse7", "eclipse7x"):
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


# ======================================================================================
# ECLIPSE RUBRO (a versão difícil): o eclipse de sangue, no carmesim e negro da paleta do roster,
# com adereços seus, como o POENTE para o HÉLIO: a coroa de espigões no elmo (no lugar da coroa do
# eclipse) e as lágrimas acesas na viseira; o sol negro com oito lâminas em crescente por cima da
# capa; os crescentes a pairar sobre os ombros; as veias acesas no peito; a lâmina em crescente no
# braçal esquerdo; e a Foice do Eclipse (rig "eclipse7x") no lugar da espada grande.
# ======================================================================================
def rubro_hat(p):
    """A coroa de espigões (o chapéu, na junta da cabeça): o aro negro à volta do elmo e sete
    espigões a subir dele, o da frente o mais alto, com as pontas acesas; e duas lágrimas de luz a
    descer da fenda dos olhos pela viseira (a fenda fica livre)."""
    def lat_of(lon):
        return 24.0 + 10.0 * max(0.0, 1.0 - abs(lon + 90.0) / 90.0)
    edge(p, "trim", [on_helm(lon, lat_of(lon), 0.012) for lon in range(-180, 181, 10)], 0.012)
    edge(p, "glow", [on_helm(lon, lat_of(lon) - 4.0, 0.016) for lon in range(-170, 171, 10)], 0.005)
    for lon, ln in ((-90, 0.21), (-60, 0.17), (-120, 0.17), (-30, 0.14), (-150, 0.14), (0, 0.11), (-180, 0.11)):
        lat = lat_of(lon)
        base = on_helm(lon, lat, 0.01)
        n = (on_helm(lon, lat, 0.05) - on_helm(lon, lat, 0.0)).normalized()
        d = (Vector((0.0, 1.0, 0.0)) + n * 0.4).normalized()
        cone(p, "dark", base, d, 0.032, ln, 10)
        ball(p, "glow", base + d * (ln * 0.86), 0.015, 8)
    for lon in (-104, -76):
        edge(p, "glow", [on_helm(lon + (lon + 90) * 0.1 * k, -12.0 - 9.0 * k, 0.03) for k in range(4)], 0.005)


RSUN_C = Vector((0.0, 1.6, 0.56))               # o sol negro, atrás da capa e acima dela
CRESCENT = [(0.0, 0.03), (0.06, 0.05), (0.12, 0.056), (0.18, 0.044), (0.25, 0.0), (0.17, 0.014), (0.11, 0.016), (0.05, 0.004), (0.0, -0.03)]


def black_sun(p):
    """O sol negro: o disco escuro, a coroa vermelha acesa, o aro de prata, oito lâminas em
    crescente à volta com as pontas em brasa e o mastro que o segura por cima da capa."""
    m = T(*RSUN_C) @ Matrix.Rotation(math.radians(90), 4, "X")
    R = 0.25
    lathe(p, "dark", m, [(0.0, -0.016), (R, -0.016), (R, 0.016), (0.0, 0.016)], 40)
    mring(p, "glow", m, R + 0.03, 0.026, 48, 6)
    mring(p, "glow", sub(m, 0, -0.018, 0), R * 0.55, 0.01, 40, 5)
    mring(p, "trim", m, R + 0.07, 0.012, 52, 5)
    face = T(*RSUN_C)                                  # XY do mundo: o plano do disco
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        blade = face @ Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((R + 0.08, 0.0, 0.0))
        extruded(p, "metal", blade, CRESCENT if i % 2 == 0 else [(x * 0.8, y * 0.8) for x, y in CRESCENT], 0.014)
        tip = blade @ Vector(((0.25 if i % 2 == 0 else 0.2), 0.0, 0.0))
        ball(p, "glow", tip, 0.015, 8)
    top = Vector((0.0, 1.67, 0.2))
    rod(p, "dark", top, RSUN_C - Vector((0.0, 0.0, 0.018)), 0.024, 10)
    mring(p, "trim", frame(top.lerp(RSUN_C, 0.5), RSUN_C - top), 0.03, 0.008, 12, 4)


# As veias do peito (lon, y acima do centro do peito), do núcleo do eclipse para fora, do lado
# direito; o esquerdo é o espelho.
VEINS = (((-100, 0.13), (-114, 0.17), (-126, 0.15), (-140, 0.2)),
         ((-100, 0.07), (-117, 0.045), (-130, 0.065), (-146, 0.025)),
         ((-96, 0.0), (-104, -0.08), (-99, -0.15), (-108, -0.22)))


def rubro_extra(p):
    black_sun(p)
    for side in (-1, 1):
        for stroke in VEINS:
            for role, lift, r in (("dark", 0.026, 0.008), ("glow", 0.031, 0.0045)):
                pts = [rev_point(CHEST, TRUNK, FLAT, lon if side < 0 else -180.0 - lon, y, lift)[0] for lon, y in stroke]
                edge(p, role, pts, r)
        # O crescente a pairar sobre o ombro, preso ao cimo da ombreira por um espigão negro.
        c = Vector((side * 0.5, 2.1, 0.04))
        rod(p, "dark", (side * 0.47, 1.83, 0.02), c - Vector((0.0, 0.13, 0.0)), 0.012, 8)
        arc_tube(p, "glow", T(*c) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.13, 0.018, 200, 340, 18, 6)
        arc_tube(p, "dark", T(*(c + Vector((0, 0, 0.012)))) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.152, 0.011, 205, 335, 18, 5)


WRIST_BLADE = [(0.0, -0.03), (0.05, -0.02), (0.1, 0.03), (0.13, 0.1), (0.13, 0.17), (0.1, 0.25), (0.09, 0.16), (0.085, 0.1),
               (0.06, 0.05), (0.02, 0.02), (0.0, 0.03)]


def rubro_arms(p):
    """Os braços do ECLIPSE com a lâmina em crescente de lado no braçal esquerdo, curva para o
    cotovelo, com o gume aceso."""
    eclipse_arms(p)
    e, wr = ELBOW_L, WRIST_L
    along = (e - wr).normalized()
    out = Vector((-1.0, 0.0, 0.0))
    out = (out - along * out.dot(along)).normalized()
    base = wr.lerp(e, 0.42) + out * 0.085
    m = frame(base, along, front=out.cross(along))      # X local = para fora, Y = para o cotovelo
    extruded(p, "metal", m, WRIST_BLADE, 0.012)
    for a, b in zip(WRIST_BLADE[1:6], WRIST_BLADE[2:7]):
        rod(p, "glow", at(m, a[0] * 1.04, a[1], 0), at(m, b[0] * 1.04, b[1], 0), 0.004, 6)
    mbox(p, "dark", sub(m, 0.0, 0.05, 0), (0.05, 0.1, 0.03), 0.006)


# A Foice do Eclipse (rig "eclipse7x"), como a lança do POENTE: calmo, o antebraço desce um pouco,
# meia haste recolhe para dentro do braçal e a lâmina deita-se para trás ao longo dela; a lutar, o
# antebraço levanta-se, a haste avança pelo anel do eclipse e a lâmina põe-se de pé, curva para a
# frente.
SCYTHE = [(-0.03, 0.0), (-0.035, 0.1), (-0.02, 0.2), (0.02, 0.29), (0.09, 0.36), (0.18, 0.4), (0.28, 0.41),
          (0.2, 0.37), (0.12, 0.33), (0.06, 0.26), (0.03, 0.17), (0.025, 0.08), (0.03, 0.0)]


@piece("RForearm", "Arm", (0, 0, 0), [K(0.0, deg=-30.0), K(0.36)], rig="eclipse7x")
def eclipse7x_rforearm(p):
    right_vambrace(p)


@piece("Gun", "RForearm", (0, 0.44, 0), [K(0.0, (0, -0.34, 0)), K(0.3, (0, -0.34, 0)), K(0.56, (0, 0.008, 0)), K(0.6)], rig="eclipse7x")
def eclipse7x_gun(p):
    """A haste da foice (o cano do jogo): negra, com os anéis de prata, a pega enrolada, a charneira
    da lâmina de lado (com o eclipse) e o espigão curto da ponta."""
    L = REACH
    lathe(p, "dark", FM, [(0.0, 0.44), (0.034, 0.45), (0.032, L - 0.1), (0.042, L - 0.085), (0.042, L - 0.03), (0.0, L - 0.02)], 16)
    for v in (0.56, 0.62, 0.68, L - 0.12):
        mring(p, "trim", F(0, v, 0), 0.036, 0.008, 16, 5)
    for k in range(10):
        mring(p, "metal", F(0, 0.76 + k * 0.03, 0, rot=(14, 0, 0)), 0.035, 0.006, 14, 4)
    u_axis = (FM.to_3x3() @ Vector((1, 0, 0))).normalized()
    for s_ in (-1, 1):
        ring_bolt(p, frame(at(FM, s_ * 0.042, L - 0.06, 0), u_axis * s_), 0.03)
    cone(p, "trim", Vector(at(FM, 0, L - 0.025, 0)), AXIS, 0.024, 0.08, 10)


@piece("RScythe", "Gun", (0, REACH - 0.06, 0),
       [K(0.0, axis=(1, 0, 0), deg=90.0), K(0.56, axis=(1, 0, 0), deg=90.0), K(0.7, axis=(1, 0, 0), deg=-8.0), K(0.74)], rig="eclipse7x")
def eclipse7x_rscythe(p):
    """A lâmina em crescente: de pé na ponta da haste, curva para a frente, com o dorso de prata e o
    gume aceso a vermelho (calma, deita-se para trás ao longo da haste)."""
    w_axis = (FM.to_3x3() @ Vector((0, 0, 1))).normalized()
    u_axis = (FM.to_3x3() @ Vector((1, 0, 0))).normalized()
    b = frame(at(FM, 0, REACH - 0.06, 0), w_axis, front=u_axis)       # X local = ao longo da haste
    extruded(p, "metal", b, SCYTHE, 0.016)
    for a, c in zip(SCYTHE[:6], SCYTHE[1:7]):
        rod(p, "trim", at(b, a[0], a[1], 0), at(b, c[0], c[1], 0), 0.007, 6)
    for a, c in zip(SCYTHE[6:12], SCYTHE[7:13]):
        rod(p, "glow", at(b, a[0], a[1], 0), at(b, c[0], c[1], 0), 0.005, 6)
    mbox(p, "dark", sub(b, 0.0, 0.03, 0), (0.07, 0.06, 0.03), 0.006)


# ======================================================================================
# As pernas: placas angulosas em quilha (no espaço da perna: anca na origem, chão em y = -0,86)
# ======================================================================================
def ring6(y, half, front, back, out, keel=0.0):
    """Um anel de seis pontos (frente, frente-fora, trás-fora, trás, trás-dentro, frente-dentro)."""
    return [Vector((0.0, y, front - keel)), Vector((out * half, y, front * 0.6)), Vector((out * half, y, back * 0.8)),
            Vector((0.0, y, back)), Vector((-out * half * 0.92, y, back * 0.8)), Vector((-out * half * 0.92, y, front * 0.6))]


def eclipse_leg(p, out):
    import mech_parts
    mech_parts.LAST_KNEE = KNEE_Y
    mech_parts.LAST_ANKLE = ANKLE_Y
    mech_parts.LAST_TOE = (TOE_Y, TOE_Z)
    g = GROUND
    ox = "x" if out > 0 else "-x"
    with zone(p, "_thigh"):
        ball(p, "metal", (0, 0, 0), 0.055, 16)
        mring(p, "dark", axis_frame((out * 0.03, 0, 0), ox), 0.05, 0.012, 18, 4)
        rod(p, "dark", (out * 0.01, -0.02, 0), (0, KNEE_Y + 0.03, 0), 0.038, 12)
        # O coxote em prisma de seis faces, com a quilha de prata à frente e o néon ao longo dela.
        top, bot = ring6(-0.04, 0.1, -0.1, 0.075, out, 0.02), ring6(KNEE_Y + 0.075, 0.08, -0.085, 0.06, out, 0.018)
        prism(p, "shell", top, bot, 0.018)
        edge(p, "trim", [top[0], bot[0]], 0.012, (0, 0, -0.006))
        rod(p, "glow", top[0].lerp(bot[0], 0.15) + Vector((out * 0.014, 0, -0.004)), top[0].lerp(bot[0], 0.85) + Vector((out * 0.012, 0, -0.004)), 0.005, 6)
        edge(p, "trim", top + [top[0]], 0.009, (0, 0.004, 0))
        # As escarcelas: três lâminas à frente e por fora da anca.
        for k in range(3):
            y0 = 0.06 - 0.06 * k
            y1 = y0 - 0.075
            q = [(out * 0.01, y0, -0.15 - 0.006 * k), (out * 0.16, y0, -0.06), (out * 0.15, y1, -0.055), (out * 0.005, y1, -0.14 - 0.006 * k)]
            slab(p, "shell", q, 0.016)
            slab(p, "trim", [(q[3][0], y1 + 0.014, q[3][2] - 0.004), (q[2][0], y1 + 0.014, q[2][2] - 0.004), q[2], q[3]], 0.02)
        ring_bolt(p, axis_frame((out * 0.145, 0.02, 0.0), ox), 0.024)
        piston(p, (0, -0.06, 0.075), (0, KNEE_Y + 0.07, 0.065), 0.015)
        # A joelheira em bico, com o espigão para a frente e o eclipse do lado de fora.
        sphere_panel(p, "shell", T(0, KNEE_Y, -0.03), 0.085, (-50, 70), (-160, -20), 0.02, (10, 6))
        sphere_panel(p, "trim", T(0, KNEE_Y, -0.03), 0.088, (-53, -45), (-158, -22), 0.012, (10, 1))
        cone(p, "trim", Vector((0, KNEE_Y + 0.01, -0.1)), Vector((0, 0.25, -1.0)), 0.026, 0.09)
        fan(p, "trim", T(out * 0.078, KNEE_Y, 0.0) @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.85, 0.014)
        ring_bolt(p, axis_frame((out * 0.088, KNEE_Y, 0.0), ox), 0.03)
    with zone(p, "_shin"):
        mtube(p, "dark", axis_frame((0, KNEE_Y, 0), "x"), 0.048, 0.12, 16, bevel=0.005)
        rod(p, "dark", (0, KNEE_Y - 0.02, 0), (0, ANKLE_Y + 0.02, 0), 0.032, 12)
        # A greva em prisma, com a quilha à frente, o néon e a barriga da perna atrás.
        top, bot = ring6(KNEE_Y - 0.06, 0.085, -0.095, 0.08, out, 0.018), ring6(ANKLE_Y + 0.06, 0.062, -0.075, 0.055, out, 0.014)
        prism(p, "shell", top, bot, 0.016)
        edge(p, "trim", [top[0], bot[0]], 0.011, (0, 0, -0.006))
        rod(p, "glow", top[0].lerp(bot[0], 0.1) + Vector((-out * 0.013, 0, -0.004)), top[0].lerp(bot[0], 0.9) + Vector((-out * 0.011, 0, -0.004)), 0.005, 6)
        edge(p, "trim", top + [top[0]], 0.009, (0, 0.004, 0))
        edge(p, "trim", bot + [bot[0]], 0.008, (0, -0.004, 0))
    with zone(p, "_foot"):
        mtube(p, "dark", axis_frame((0, ANKLE_Y, 0), "x"), 0.042, 0.11, 14, bevel=0.005)
        ring_bolt(p, axis_frame((out * 0.057, ANKLE_Y, 0.0), ox), 0.026)
        for s_ in (-1, 1):
            mbox(p, "dark", T(s_ * 0.05, ANKLE_Y - 0.04, 0.0), (0.018, 0.08, 0.07), 0.006)
        mbox(p, "rubber", T(0, g + 0.014, -0.015), (0.14, 0.028, 0.25), 0.01)
        mbox(p, "dark", T(0, g + 0.048, -0.01), (0.122, 0.05, 0.21), 0.012)
        # O sapato de lâminas angulosas, do tornozelo à biqueira, e o esporão no calcanhar.
        a, b = Vector((0, ANKLE_Y - 0.01, -0.05)), Vector((0, g + 0.064, TOE_Z))
        nrm = Vector((0, -(b - a).z, (b - a).y)).normalized()
        if nrm.y < 0:
            nrm = -nrm
        for t0, t1, lift, w0, w1 in ((0.0, 0.42, 0.0, 0.124, 0.13), (0.34, 0.72, 0.008, 0.13, 0.136), (0.64, 1.0, 0.016, 0.136, 0.14)):
            q0, q1 = a.lerp(b, t0) + nrm * (0.012 + lift), a.lerp(b, t1) + nrm * (0.012 + lift)
            slab(p, "shell", [(-w0 / 2, q0.y, q0.z), (w0 / 2, q0.y, q0.z), (w1 / 2, q1.y, q1.z), (-w1 / 2, q1.y, q1.z)], 0.016)
            e0 = q1 + (q0 - q1).normalized() * 0.012
            slab(p, "trim", [(-w1 / 2 - 0.002, e0.y, e0.z), (w1 / 2 + 0.002, e0.y, e0.z), (w1 / 2 + 0.002, q1.y + 0.002, q1.z),
                             (-w1 / 2 - 0.002, q1.y + 0.002, q1.z)], 0.02)
        mbox(p, "trim", T(0, g + 0.05, 0.095), (0.13, 0.06, 0.04), 0.012)
        # A espora: a haste de prata para trás do calcanhar e a roseta de oito pontas, de pé, com o
        # centro aceso (no lugar do esporão).
        rod(p, "metal", (0, g + 0.058, 0.112), (0, g + 0.072, 0.17), 0.008, 8)
        rowel = frame((0, g + 0.074, 0.188), (0, 1, 0), front=(1, 0, 0))
        star = [((0.036 if k % 2 == 0 else 0.013) * math.cos(math.radians(k * 22.5)),
                 (0.036 if k % 2 == 0 else 0.013) * math.sin(math.radians(k * 22.5))) for k in range(16)]
        extruded(p, "metal", rowel, star, 0.006)
        ball(p, "glow", (0, g + 0.074, 0.188), 0.009, 8)
        for s_ in (-1, 1):
            mtube(p, "dark", axis_frame((s_ * 0.006, g + 0.074, 0.188), "x"), 0.006, 0.004, 8)
        for s_ in (-1, 1):
            mbox(p, "shell", T(s_ * 0.068, g + 0.045, -0.015), (0.012, 0.05, 0.2), 0.004, 1)
    with zone(p, "_toe"):
        tip = frame((0, g + 0.03, TOE_Z - 0.08), (0, 0, -1), front=(0, 1, 0))
        mbox(p, "shell", tip, (0.13, 0.16, 0.052), 0.014, 2, taper=(0.3, 0.5))
        mbox(p, "rubber", T(0, g + 0.01, TOE_Z - 0.07), (0.12, 0.02, 0.14), 0.006)
        cone(p, "trim", Vector((0, g + 0.03, TOE_Z - 0.15)), Vector((0, 0.05, -1.0)), 0.018, 0.07, 8)


def define(part):
    """Regista as peças do ECLIPSE v4 (eclipse7_*, com a coroa do eclipse no chapéu) e as do ECLIPSE
    RUBRO (eclipse7x_*), e escreve os rigs (eclipse7, a espada grande; eclipse7x, a Foice do Eclipse)."""
    part("eclipse7_head")(eclipse_helm)
    part("eclipse7_hat")(eclipse_crown)
    part("eclipse7x_hat")(rubro_hat)
    part("eclipse7x_extra")(rubro_extra)
    part("eclipse7x_arm")(rubro_arms)
    part("eclipse7_torso")(eclipse_torso)
    part("eclipse7_back")(eclipse_back)
    part("eclipse7_shoulders")(eclipse_shoulders)
    part("eclipse7_arm")(eclipse_arms)
    part("eclipse7_leg_l")(lambda p: eclipse_leg(p, -1))
    part("eclipse7_leg_r")(lambda p: eclipse_leg(p, 1))
    for pc in PIECES:
        part(pc["fn"].__name__)(pc["fn"])
    write_rig()
