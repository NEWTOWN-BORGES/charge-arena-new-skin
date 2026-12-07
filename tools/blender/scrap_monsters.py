"""Os monstros do MATA-MATA, feitos como os nossos robôs (mech_kit.py: chapas boleadas, parafusos,
tubos, rolamentos, luzes).

Os robôs de lata dos covis, monstrinhos de sucata de 1 a 1,4 m:
- LATA: uma lata de conserva com o rebordo enrolado, a argola da tampa, um olho grande e duas
  perninhas;
- MOLA: uma cabeça redonda de dois olhos e antena em cima de uma mola (salta);
- PARAFUSO: a cabeça sextavada de um parafuso, com a rosca por baixo (gira como um pião);
- PISTÃO: um bloco de motor com um pistão que bombeia, escapes e olhos nas hastes, em patas de
  caranguejo;
- ENGRENAGEM: uma roda dentada que rola pelo rio, com o olho no cubo.

Os três barões dos fossos, de 2,6 a 4,5 m:
- TITÃ DE SUCATA: um gigante de carros prensados, ombros de pneus, punhos enormes e a viseira
  vermelha;
- DRAGÃO DE FERRO: o corpo em barris de chapa, pescoço e cabeça com maxilas e cornos, asas de
  chapa com varetas e a cauda com o espigão;
- ARAUTO DA FORJA: um escaravelho blindado com a fornalha acesa às costas, a chaminé e o corno de
  aríete.

    python3 tools/blender/scrap_monsters.py [saida.glb]

Escreve art/robots/monstros.glb: cada peça é um nó na raiz com uma malha por papel de cor, como os
outros kits dos robôs (o jogo pinta-as e põe-lhes o contorno). As peças que mexem estão à parte,
cada uma no seu pivô (o jogo anima-as): ver PIVOTS em scripts/brawl/brawl_monsters.gd.
Coordenadas em unidades do Godot: Y para cima, frente em -Z, direita em +X.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import robot_kit as kit  # noqa: E402  (prepara o mech_kit)
from mech_kit import axis_frame, bolts, capsule, dome, frame, lathe, mbox, mring, mtube, rod, sub, vents  # noqa: E402
from mech_parts import T  # noqa: E402

OUTPUT = kit.ROOT / "art" / "robots" / "monstros.glb"


def eye(p, m, radius, role="glow"):
    """Um olho de robô: o aro escuro, a lente acesa e o brilho."""
    mtube(p, "dark", m, radius * 1.25, radius * 0.5, 18, bevel=radius * 0.15)
    mtube(p, role, sub(m, 0, radius * 0.22, 0), radius, radius * 0.2, 18)
    mtube(p, "shell", sub(m, radius * 0.35, radius * 0.34, -radius * 0.35), radius * 0.22, 0.01, 8)


def front(origin, normal=(0, 0, -1)):
    """Um referencial com o Y local a sair da superfície (para olhos, luzes, parafusos)."""
    return frame(origin, normal, front=(0, 1, 0))


# ================================================================ os robôs de lata
def lata_body(p):
    # A lata (pivô na anca, y = 0): o corpo, os rebordos enrolados, as nervuras e o rótulo.
    can = T(0, 0.38, 0)
    lathe(p, "shell", can, [(0.0, 0.0), (0.27, 0.0), (0.3, 0.03), (0.3, 0.68), (0.27, 0.71), (0.0, 0.71)], 22, True, True)
    for y in (0.02, 0.69):
        mring(p, "metal", sub(can, 0, y, 0), 0.3, 0.025, 22, 6)
    for y in (0.16, 0.55):
        mring(p, "shell", sub(can, 0, y, 0), 0.302, 0.012, 22, 4)
    lathe(p, "label", can, [(0.304, 0.22), (0.304, 0.5)], 22)
    # A argola da tampa e um amolgado.
    mring(p, "metal", frame((0.08, 1.11, 0.02), (0, 1, 0)), 0.07, 0.012, 14, 4)
    mbox(p, "metal", T(0.0, 1.1, 0.02), (0.05, 0.02, 0.05), 0.008, 1)
    # O olho grande, à frente, e a pala.
    eye(p, front((0, 0.83, -0.3)), 0.12)
    mbox(p, "dark", sub(front((0, 0.98, -0.29)), 0, 0, 0, rot=(0, 0, 0)), (0.3, 0.03, 0.06), 0.01, 1)
    # Os bracinhos de arame com pinças.
    for s in (-1, 1):
        a = Vector((0.3 * s, 0.68, 0.0))
        b = Vector((0.48 * s, 0.5, -0.12))
        rod(p, "dark", a, b, 0.022, 8)
        mtube(p, "metal", axis_frame(a, "x"), 0.04, 0.05, 10)
        for k in (-1, 1):
            rod(p, "metal", b, b + Vector((0.05 * s, -0.06, -0.04 + 0.04 * k)), 0.012, 6)
    # Parafusos à volta do rótulo e uma antena torta.
    bolts(p, axis_frame((0, 0.6, 0), "y"), 0.31, 8, size=0.014, proud=0.0)
    rod(p, "dark", (-0.12, 1.1, 0.06), (-0.2, 1.32, 0.12), 0.012, 6)
    capsule(p, "glow", frame((-0.2, 1.33, 0.12), (0, 1, 0)), 0.03, 0.06, 10)


def lata_leg(p):
    # Uma perninha (pivô na anca, a pender até ao chão): coxa de arame, joelho e o pé de chapa.
    mtube(p, "metal", axis_frame((0, 0, 0), "x"), 0.05, 0.08, 12)
    rod(p, "dark", (0, 0, 0), (0, -0.2, 0.02), 0.03, 8)
    mtube(p, "dark", axis_frame((0, -0.2, 0.02), "x"), 0.035, 0.07, 10)
    rod(p, "dark", (0, -0.2, 0.02), (0, -0.34, 0), 0.026, 8)
    mbox(p, "trim", T(0, -0.355, -0.05), (0.14, 0.05, 0.22), 0.02, 1)


def mola_body(p):
    # A cabeça (pivô no topo da mola, y = 0): esfera de chapa com a costura e dois olhos.
    head = T(0, 0.32, 0)
    dome(p, "shell", head, 0.34, 0.34, 18, 6, base=False)
    dome(p, "shell", sub(head, 0, 0, 0, rot=(180, 0, 0)), 0.34, 0.24, 18, 5, base=False)
    mring(p, "trim", head, 0.345, 0.03, 22, 6)
    for s in (-1, 1):
        eye(p, front((0.13 * s, 0.42, -0.3), (0.25 * s, 0.1, -1)), 0.075)
    # A antena de mola e as orelhas de rolamento.
    rod(p, "dark", (0, 0.64, 0), (0.04, 0.86, 0.0), 0.012, 6)
    capsule(p, "glow", frame((0.04, 0.88, 0), (0, 1, 0)), 0.035, 0.07, 10)
    for s in (-1, 1):
        mtube(p, "metal", axis_frame((0.34 * s, 0.33, 0), "x"), 0.07, 0.06, 14, bevel=0.01)
        bolts(p, sub(axis_frame((0.37 * s, 0.33, 0), "x" if s > 0 else "-x"), 0, 0, 0), 0.045, 4, size=0.01)
    # A boca de grelha.
    vents(p, sub(front((0, 0.2, -0.31)), 0, 0, 0), 3, 0.14, spacing=0.03)
    # O encaixe da mola por baixo.
    mtube(p, "dark", T(0, 0.0, 0), 0.12, 0.06, 14)


def mola_spring(p):
    # A mola (de y = 0 a y = 0.55) em espiral, e o pé redondo de borracha.
    turns, steps, radius = 5, 60, 0.14
    pts = [Vector((math.cos(i / steps * turns * math.tau) * radius, 0.06 + 0.5 * i / steps,
                   math.sin(i / steps * turns * math.tau) * radius)) for i in range(steps + 1)]
    for a, b in zip(pts, pts[1:]):
        rod(p, "metal", a, b, 0.022, 6)
    mtube(p, "rubber", T(0, 0.03, 0), 0.2, 0.06, 16, bevel=0.015)


def parafuso_body(p):
    # A cabeça sextavada (com o chanfro) e a anilha, o olho e os bracinhos; a rosca por baixo.
    mtube(p, "shell", T(0, 0.88, 0), 0.36, 0.26, 6, bevel=0.03)
    mtube(p, "metal", T(0, 0.73, 0), 0.4, 0.04, 20, bevel=0.01)
    mbox(p, "dark", T(0, 1.02, 0), (0.42, 0.03, 0.08), 0.01, 1)          # a fenda da chave
    eye(p, front((0, 0.88, -0.31)), 0.1)
    lathe(p, "metal", T(0, 0, 0), [(0.0, 0.05), (0.08, 0.12), (0.14, 0.24), (0.15, 0.72)], 14, True)
    for k in range(9):
        y = 0.16 + k * 0.06
        mring(p, "dark", frame((0, y, 0), (0.12, 1, 0)), 0.15, 0.012, 14, 4)
    for s in (-1, 1):
        a = Vector((0.36 * s, 0.86, 0))
        b = Vector((0.56 * s, 0.7, -0.08))
        rod(p, "dark", a, b, 0.02, 8)
        mbox(p, "trim", T(*b), (0.09, 0.09, 0.09), 0.02, 1)
    capsule(p, "glow", frame((0.2, 1.04, 0.14), (0, 1, 0)), 0.03, 0.05, 8)


def pistao_body(p):
    # O bloco do motor (pivô no chão) em patas de caranguejo, a camisa do pistão, escapes e olhos.
    mbox(p, "shell", T(0, 0.55, 0), (0.86, 0.36, 0.56), 0.06, 2)
    mbox(p, "trim", T(0, 0.55, -0.29), (0.7, 0.2, 0.04), 0.02, 1)
    vents(p, sub(front((0.0, 0.55, -0.31)), 0, 0, 0), 3, 0.4, spacing=0.05)
    mtube(p, "dark", T(0, 0.86, 0.04), 0.17, 0.28, 16, bevel=0.02)
    for y in (0.76, 0.86, 0.96):
        mring(p, "metal", T(0, y, 0.04), 0.18, 0.012, 16, 4)
    for s in (-1, 1):
        rod(p, "metal", (0.3 * s, 0.72, 0.2), (0.36 * s, 1.05, 0.3), 0.04, 10)
        mtube(p, "dark", frame((0.36 * s, 1.07, 0.3), (0.1 * s, 1, 0.2)), 0.05, 0.06, 10)
        # Os olhos nas hastes.
        rod(p, "dark", (0.22 * s, 0.72, -0.2), (0.28 * s, 0.98, -0.26), 0.018, 6)
        eye(p, front((0.28 * s, 1.0, -0.3)), 0.06)
        # Três patas de cada lado (de caranguejo): curtas, grossas e com sapata.
        for k in (-1, 0, 1):
            hip = Vector((0.42 * s, 0.45, k * 0.2))
            knee = Vector((0.66 * s, 0.6, k * 0.27))
            toe = Vector((0.76 * s, 0.06, k * 0.31))
            rod(p, "dark", hip, knee, 0.055, 8)
            rod(p, "trim", knee, toe, 0.05, 8)
            mtube(p, "metal", axis_frame(knee, "z"), 0.07, 0.1, 10)
            mbox(p, "rubber", T(toe.x, 0.03, toe.z), (0.14, 0.06, 0.14), 0.02, 1)
    bolts(p, sub(T(0, 0.73, 0), 0, 0, 0), 0.32, 8, size=0.015)


def pistao_rod(p):
    # A haste e a cabeça do pistão (pivô no topo da camisa: bombeia para cima e para baixo).
    rod(p, "metal", (0, 0, 0.04), (0, 0.26, 0.04), 0.06, 12)
    mtube(p, "trim", T(0, 0.28, 0.04), 0.13, 0.08, 16, bevel=0.02)
    mtube(p, "dark", axis_frame((0, 0.28, 0.04), "x"), 0.03, 0.3, 8)


def engrenagem_wheel(p):
    # A roda dentada (pivô no cubo; roda à volta do X): o aro, 14 dentes, os raios e o cubo.
    m = axis_frame((0, 0, 0), "x")
    mtube(p, "shell", m, 0.52, 0.22, 28, bevel=0.02)
    mtube(p, "dark", m, 0.3, 0.24, 20)
    for k in range(14):
        a = k / 14 * math.tau
        c = Vector((0, math.cos(a) * 0.6, math.sin(a) * 0.6))
        mbox(p, "shell", frame(c, Vector((0, math.cos(a), math.sin(a))), front=(1, 0, 0)), (0.16, 0.14, 0.2), 0.02, 1)
    for k in range(5):
        a = k / 5 * math.tau
        rod(p, "trim", (0, 0, 0), (0, math.cos(a) * 0.3, math.sin(a) * 0.3), 0.04, 8)


def engrenagem_body(p):
    # O cubo (que não roda): o olho de cada lado, a manivela e uma luz em cima.
    for s in (-1, 1):
        m = axis_frame((0.14 * s, 0, 0), "x" if s > 0 else "-x")
        mtube(p, "metal", m, 0.16, 0.08, 18, bevel=0.015)
        eye(p, sub(m, 0, 0.06, 0), 0.09)
    rod(p, "dark", (0, 0.0, 0), (0, 0.72, 0.05), 0.03, 8)
    capsule(p, "glow", frame((0, 0.74, 0.05), (0, 1, 0)), 0.05, 0.1, 10)
    mbox(p, "trim", T(0, 0.62, 0.05), (0.2, 0.06, 0.06), 0.015, 1)


# ================================================================ os barões
def tita_torso(p):
    # O tronco (pivô na anca, y = 0): carros prensados empilhados, a grelha do radiador, os ombros
    # de pneus, a cabeça pequena com a viseira e as chaminés de escape nas costas.
    layers = [("shell", 0.0, 1.7, 1.25), ("label", 0.5, 1.95, 1.35), ("team", 1.0, 2.1, 1.4), ("shell", 1.5, 2.0, 1.3)]
    for k, (role, y, w, d) in enumerate(layers):
        mbox(p, role, sub(T(0, y + 0.25, 0), 0.04 * (k % 2), 0, 0, rot=(0, 3 * (k - 1.5), 0)), (w, 0.5, d), 0.06, 1)
    mbox(p, "dark", T(0, 1.05, -0.72), (1.2, 0.5, 0.08), 0.03, 1)
    mtube(p, "dark", frame((0, 1.65, -0.72), (0, 0, -1)), 0.26, 0.1, 18)
    mtube(p, "glow", frame((0, 1.65, -0.78), (0, 0, -1)), 0.19, 0.06, 18)
    for k in range(7):
        mbox(p, "metal", T(-0.5 + k * 1.0 / 6, 1.05, -0.77), (0.06, 0.42, 0.04), 0.01, 1)
    for s in (-1, 1):
        for k in range(3):
            mring(p, "rubber", frame((1.05 * s, 1.85 + k * 0.16, 0), (0, 1, 0)), 0.36, 0.11, 18, 6)
        bolts(p, axis_frame((0.9 * s, 0.6, -0.66), "-z"), 0.12, 4, size=0.03)
    mbox(p, "shell", T(0, 2.25, -0.15), (0.7, 0.5, 0.6), 0.08, 2)
    mbox(p, "glow", T(0, 2.28, -0.46), (0.52, 0.1, 0.04), 0.02, 1)
    mbox(p, "dark", T(0, 2.4, -0.43), (0.62, 0.08, 0.08), 0.02, 1)
    for s in (-1, 1):
        mtube(p, "metal", T(0.4 * s, 2.3, 0.62), 0.1, 0.9, 12)
        mtube(p, "dark", T(0.4 * s, 2.78, 0.62), 0.13, 0.12, 12)
    vents(p, sub(front((0.0, 0.5, 0.67), (0, 0, 1)), 0, 0, 0), 4, 1.0, spacing=0.1, height=0.03)


def tita_arm(p):
    # Um braço (pivô no ombro): o braço de viga com o pistão, o antebraço de chapa e o punho
    # enorme com os nós dos dedos.
    mtube(p, "metal", axis_frame((0, 0, 0), "x"), 0.22, 0.3, 16, bevel=0.03)
    mbox(p, "dark", T(0, -0.55, 0), (0.32, 0.9, 0.34), 0.05, 1)
    rod(p, "metal", (0.0, -0.2, -0.22), (0.0, -0.95, -0.24), 0.05, 10)
    mbox(p, "shell", T(0, -1.35, 0), (0.62, 0.8, 0.62), 0.08, 2)
    mbox(p, "trim", T(0, -1.35, -0.32), (0.5, 0.5, 0.04), 0.03, 1)
    mbox(p, "shell", T(0, -2.0, -0.05), (0.85, 0.6, 0.8), 0.12, 2)
    for k in range(4):
        mbox(p, "metal", T(-0.3 + k * 0.2, -2.12, -0.46), (0.16, 0.24, 0.1), 0.03, 1)


def tita_leg(p):
    # Uma perna atarracada (pivô na anca): a coxa de bloco, o joelho de rolamento e o pé de lagarta.
    mbox(p, "dark", T(0, -0.35, 0), (0.55, 0.7, 0.6), 0.06, 1)
    mtube(p, "metal", axis_frame((0, -0.75, 0), "x"), 0.24, 0.62, 16, bevel=0.03)
    mbox(p, "shell", T(0, -1.15, -0.05), (0.6, 0.6, 0.62), 0.07, 1)
    mbox(p, "rubber", T(0, -1.52, -0.12), (0.72, 0.2, 1.0), 0.06, 1)


def dragao_body(p):
    # O corpo (pivô no centro, à altura do peito): três barris de chapa cheios, com cintas, a placa
    # do peito, as quatro patas grossas com garras e a crista de chapas nas costas.
    for k, (z, r) in enumerate(((-0.85, 0.86), (0.1, 0.92), (1.0, 0.76))):
        m = axis_frame((0, 0, z), "z")
        mtube(p, "shell", m, r, 0.95, 18, bevel=0.08)
        mring(p, "trim", frame((0, 0, z - 0.47), (0, 0, 1)), r * 0.99, 0.06, 18, 6)
        bolts(p, axis_frame((0, 0, z - 0.48), "-z"), r * 0.8, 8, size=0.03)
    mbox(p, "metal", T(0, -0.5, -0.85), (0.9, 0.5, 0.95), 0.1, 1)
    for k in range(7):
        z = -1.2 + k * 0.42
        mbox(p, "trim", T(0, 0.92 - abs(k - 3) * 0.05, z), (0.1, 0.46, 0.36), 0.03, 1, taper=(0.4, 0.35))
    for sx in (-1, 1):
        for z in (-0.85, 0.85):
            hip = Vector((0.7 * sx, -0.3, z))
            knee = Vector((1.0 * sx, -0.75, z - 0.1))
            foot = Vector((1.0 * sx, -1.3, z - 0.22))
            rod(p, "dark", hip, knee, 0.22, 10)
            rod(p, "shell", knee, foot, 0.18, 10)
            mtube(p, "metal", axis_frame(knee, "x"), 0.24, 0.36, 12)
            mbox(p, "dark", T(foot.x, foot.y - 0.02, foot.z - 0.1), (0.42, 0.14, 0.52), 0.04, 1)
            for c in (-1, 0, 1):
                rod(p, "metal", foot + Vector((0.13 * c, 0, -0.3)), foot + Vector((0.15 * c, -0.06, -0.52)), 0.05, 6)


def dragao_head(p):
    # O pescoço e a cabeça (pivô na base do pescoço, à frente do corpo; a frente é -Z).
    pts = [Vector((0, 0, 0)), Vector((0, 0.5, -0.4)), Vector((0, 1.0, -0.65)), Vector((0, 1.4, -0.95))]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        rod(p, "shell", a, b, 0.42 - k * 0.05, 14)
        mring(p, "trim", frame(b, b - a), 0.4 - k * 0.05, 0.05, 16, 4)
        mbox(p, "trim", T(b.x, b.y + 0.36 - k * 0.05, b.z + 0.1), (0.08, 0.3, 0.28), 0.02, 1, taper=(0.4, 0.4))
    head = pts[-1]
    mbox(p, "shell", T(head.x, head.y + 0.08, head.z - 0.45), (0.82, 0.56, 1.1), 0.12, 2, taper=(0.85, 0.9))
    mbox(p, "dark", T(head.x, head.y - 0.26, head.z - 0.55), (0.7, 0.18, 0.95), 0.06, 1)       # a maxila de baixo
    mbox(p, "glow", T(head.x, head.y - 0.14, head.z - 0.62), (0.56, 0.06, 0.78), 0.02, 1)      # a goela acesa
    for k in range(6):
        for side in (-1, 1):
            mbox(p, "metal", T(head.x + side * 0.3, head.y - 0.12, head.z - 0.25 - k * 0.12), (0.05, 0.12, 0.05), 0.01, 1, taper=(0.3, 0.3))
    for s in (-1, 1):
        eye(p, front((head.x + 0.3 * s, head.y + 0.2, head.z - 0.78), (0.6 * s, 0.25, -1)), 0.09)
        rod(p, "metal", (head.x + 0.24 * s, head.y + 0.32, head.z - 0.15), (head.x + 0.42 * s, head.y + 0.95, head.z + 0.35), 0.09, 8)
        rod(p, "metal", (head.x + 0.42 * s, head.y + 0.95, head.z + 0.35), (head.x + 0.46 * s, head.y + 1.15, head.z + 0.62), 0.05, 8)
        capsule(p, "glow", frame((head.x + 0.14 * s, head.y + 0.1, head.z - 1.0), (0, 0, -1)), 0.04, 0.06, 8)


def _tri(p, role, a, b, c):
    import bmesh
    for order in ((a, b, c), (a, c, b)):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new(q) for q in order])
        p.add(role, bm, T(0, 0, 0))


def dragao_wing(p):
    # Uma asa (pivô no ombro, a abrir para +X): o braço de tubo até ao cotovelo, quatro varetas em
    # leque e a chapa entre elas (dos dois lados).
    root = Vector((0, 0, 0))
    elbow = Vector((1.3, 0.7, 0.0))
    tips = [Vector((3.3, 1.3, 0.4)), Vector((3.6, 0.5, -0.7)), Vector((3.0, -0.1, -1.6)), Vector((1.7, -0.25, -2.0))]
    rod(p, "dark", root, elbow, 0.12, 10)
    mtube(p, "metal", axis_frame(elbow, "z"), 0.15, 0.24, 12)
    for t in tips:
        rod(p, "dark", elbow, t, 0.055, 8)
        mtube(p, "metal", frame(t, t - elbow), 0.06, 0.18, 8, radius2=0.0)
    for a, b in zip(tips, tips[1:]):
        _tri(p, "trim", elbow, a, b)
    _tri(p, "trim", root, elbow, tips[-1])
    _tri(p, "trim", root, tips[-1], Vector((0.2, -0.3, -1.3)))


def dragao_tail(p):
    # A cauda (pivô na traseira do corpo, a ir para +Z): segmentos a afinar, espinhos e o espigão.
    pts = [Vector((0, 0, 0)), Vector((0, -0.1, 0.75)), Vector((0.1, -0.3, 1.5)), Vector((0.18, -0.45, 2.2)), Vector((0.12, -0.55, 2.8))]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        rod(p, "shell", a, b, 0.42 - k * 0.08, 12)
        mring(p, "trim", frame(b, b - a), 0.4 - k * 0.08, 0.04, 12, 4)
        mbox(p, "trim", T(b.x, b.y + 0.4 - k * 0.08, b.z - 0.2), (0.07, 0.28 - k * 0.04, 0.24), 0.02, 1, taper=(0.4, 0.4))
    tip = pts[-1]
    mtube(p, "metal", frame(tip + Vector((0, 0, 0.3)), Vector((0, 0, 1))), 0.2, 0.6, 4, radius2=0.0)


def arauto_body(p):
    # O escaravelho (pivô no chão): a carapaça com as nervuras, a fornalha acesa às costas (as
    # janelas dos lados e a grelha de cima brilham) com a chaminé, o corno de aríete com cintas, os
    # olhos e as seis patas grossas com garras.
    shell = T(0, 0.72, 0.1)
    dome(p, "shell", shell, 1.3, 0.95, 20, 6, base=True)
    for k in range(5):
        mring(p, "trim", sub(shell, 0, 0, 0, rot=(0, -60 + k * 30, 90)), 1.05, 0.05, 20, 4)
    furnace = Vector((0, 1.72, 0.45))
    mbox(p, "dark", T(*furnace), (1.15, 0.85, 1.0), 0.1, 2)
    mbox(p, "trim", T(furnace.x, furnace.y + 0.45, furnace.z), (1.2, 0.08, 1.05), 0.03, 1)
    mbox(p, "glow", T(furnace.x, furnace.y + 0.5, furnace.z), (0.8, 0.04, 0.7), 0.02, 1)
    for k in range(5):
        mbox(p, "metal", T(-0.32 + k * 0.16, furnace.y + 0.53, furnace.z), (0.05, 0.04, 0.72), 0.01, 1)
    for s in (-1, 1):
        mbox(p, "glow", T(0.58 * s, furnace.y - 0.02, furnace.z), (0.04, 0.36, 0.56), 0.02, 1)
        for k in range(3):
            mbox(p, "metal", T(0.6 * s, furnace.y - 0.02, furnace.z - 0.18 + k * 0.18), (0.05, 0.4, 0.04), 0.01, 1)
    mbox(p, "glow", T(0, furnace.y - 0.05, furnace.z - 0.51), (0.62, 0.36, 0.04), 0.02, 1)
    mtube(p, "metal", T(0.3, 2.55, 0.75), 0.16, 1.0, 12)
    mtube(p, "dark", T(0.3, 3.08, 0.75), 0.21, 0.14, 12)
    mbox(p, "metal", T(0, 0.75, -1.18), (1.0, 0.7, 0.5), 0.12, 2, taper=(0.8, 0.8))
    horn = frame((0, 0.98, -1.85), (0, 0.38, -1))
    mtube(p, "metal", horn, 0.24, 1.15, 10, radius2=0.03)
    for k in range(3):
        mring(p, "trim", sub(horn, 0, -0.35 + k * 0.22, 0), 0.2 - k * 0.04, 0.03, 12, 4)
    for s in (-1, 1):
        eye(p, front((0.32 * s, 0.95, -1.43), (0.4 * s, 0.1, -1)), 0.09)
        eye(p, front((0.5 * s, 0.72, -1.36), (0.6 * s, 0.0, -1)), 0.06)
        for k in (-1, 0, 1):
            hip = Vector((0.95 * s, 0.5, k * 0.62))
            knee = Vector((1.45 * s, 0.92, k * 0.78))
            toe = Vector((1.62 * s, 0.05, k * 0.88 - 0.08))
            rod(p, "dark", hip, knee, 0.16, 8)
            rod(p, "shell", knee, toe, 0.13, 8)
            mtube(p, "metal", axis_frame(knee, "z"), 0.17, 0.24, 10)
            mbox(p, "dark", T(toe.x, 0.06, toe.z), (0.3, 0.12, 0.3), 0.03, 1)
    bolts(p, axis_frame((0, 0.75, -1.44), "-z"), 0.34, 6, size=0.035)


def define():
    kit.PARTS.clear()
    parts = {
        "mob_lata_body": lata_body, "mob_lata_leg": lata_leg,
        "mob_mola_body": mola_body, "mob_mola_spring": mola_spring,
        "mob_parafuso_body": parafuso_body,
        "mob_pistao_body": pistao_body, "mob_pistao_rod": pistao_rod,
        "mob_engrenagem_roda": engrenagem_wheel, "mob_engrenagem_body": engrenagem_body,
        "boss_tita_torso": tita_torso, "boss_tita_arm": tita_arm, "boss_tita_leg": tita_leg,
        "boss_dragao_body": dragao_body, "boss_dragao_head": dragao_head, "boss_dragao_wing": dragao_wing,
        "boss_dragao_tail": dragao_tail,
        "boss_arauto_body": arauto_body,
    }
    for name, fn in parts.items():
        kit.part(name)(fn)


def build(output):
    define()
    objects = kit.build_kit()
    bpy.ops.export_scene.gltf(filepath=str(output), export_yup=True, export_texcoords=True,
                              export_materials="EXPORT", export_extras=False, export_apply=True,
                              export_vertex_color="NONE")
    tris = {}
    for name, root in objects.items():
        n = 0
        for child in root.children:
            child.data.calc_loop_triangles()
            n += len(child.data.loop_triangles)
        tris[name] = n
    print("MONSTROS", tris, "bytes", Path(output).stat().st_size)


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT)
