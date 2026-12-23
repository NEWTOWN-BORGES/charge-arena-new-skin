"""Os tijolos dos robôs novos: a muralha de cada um, pensada para a câmara do jogo, que os vê de cima e pequenos.

    python3 tools/blender/tijolos.py        # escreve art/robots/tijolos.glb: peças "tijolo_<robô>"

Todos têm a mesma base (0,54 x 0,29) com a faixa da equipa; em cima, cada robô tem o seu objeto, com forma própria e uma parte
grande na cor da equipa, para de cima se ver logo de quem é a muralha. As cores são os papéis de cada robô (roster.json).
Unidades do Godot: Y para cima, frente -Z."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as kit  # noqa: E402  (prepara o mech_kit)
from mech_cast import T, ball, extruded  # noqa: E402
from mech_kit import axis_frame, lathe, mbox, mring, mtube, rod, sub  # noqa: E402

OUTPUT = kit.ROOT / "art" / "robots" / "tijolos.glb"
W, D = 0.54, 0.29
TIJOLOS = {}


def tijolo(fn):
    TIJOLOS[fn.__name__] = fn
    return fn


def pe(p, dark="dark"):
    mbox(p, dark, T(0, 0.030, 0), (W, 0.060, D), 0.012, 1)
    mbox(p, "team", T(0, 0.076, 0), (W - 0.016, 0.034, D - 0.016), 0.0, 1)


def deitado(x, y, z, turn=0.0):
    """Um desenho plano visto de cima: o x e o y do contorno ficam no chão, com o cimo para o fundo."""
    return T(x, y, z) @ Matrix.Rotation(math.radians(turn), 4, "Y") @ Matrix.Rotation(math.radians(-90), 4, "X")


def lamina(p, role, base, yaw, ln, w, rise=0.55, droop=0.75):
    """Uma folha pequena: duas metades dobradas na nervura, três troços."""
    bm = bmesh.new()
    d = Vector((math.cos(yaw), 0, math.sin(yaw)))
    side = Vector((-d.z, 0, d.x))
    rows = []
    for v, k in ((0.0, 0.10), (0.38, 1.0), (0.75, 0.72), (1.0, 0.0)):
        q = Vector(base) + d * ln * v + Vector((0, ln * (rise * v - droop * v * v), 0))
        rows.append([bm.verts.new(q + side * w * 0.5 * k * s + Vector((0, abs(s) * w * 0.16 * k, 0))) for s in (-1, 0, 1)] if k > 0 else [bm.verts.new(q)])
    for a, b in zip(rows, rows[1:]):
        for i in range(2):
            quad = (a[i], a[i + 1], b[i + 1], b[i]) if len(b) == 3 else (a[i], a[i + 1], b[0])
            bm.faces.new(quad)
    back = [bm.faces.new([bm.verts.new(v.co - Vector((0, 0.003, 0))) for v in reversed(f.verts)]) for f in list(bm.faces)]
    del back
    bm.normal_update()
    if sum(f.normal.y * f.calc_area() for f in list(bm.faces)[:5]) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.add(role, bm, T(0, 0, 0))


def estrela(n, r0, r1, start=90.0):
    return [((r1 if k % 2 == 0 else r0) * math.cos(math.radians(start + 180.0 * k / n)), (r1 if k % 2 == 0 else r0) * math.sin(math.radians(start + 180.0 * k / n))) for k in range(2 * n)]


@tijolo
def bit(p):
    """A cabeça do BIT em ponto pequeno: ecrã com a cara dos dois lados, auscultadores e a antena da equipa."""
    pe(p)
    lathe(p, "dark", T(0, 0.090, 0), [(0.130, 0.0), (0.090, 0.030), (0.080, 0.060)], 12)
    mbox(p, "shell", T(0, 0.300, 0), (0.41, 0.300, 0.235), 0.060, 2)
    mbox(p, "team", T(0, 0.452, 0), (0.27, 0.034, 0.150), 0.014, 1)
    for z in (-1, 1):
        mbox(p, "rubber", T(0, 0.295, z * 0.113), (0.310, 0.195, 0.022), 0.020, 1)
        for x in (-1, 1):
            mbox(p, "glow", T(x * 0.075, 0.318, z * 0.126), (0.040, 0.066, 0.006), 0.0, 1)
            mbox(p, "glow", T(x * 0.036, 0.248, z * 0.126), (0.020, 0.018, 0.006), 0.0, 1)
        mbox(p, "glow", T(0, 0.238, z * 0.126), (0.056, 0.016, 0.006), 0.0, 1)
    for x in (-1, 1):
        ear = axis_frame((x * 0.212, 0.300, 0), "x")
        mtube(p, "trim", ear, 0.074, 0.044, 14)
        mtube(p, "hazard", ear, 0.036, 0.056, 10)
    rod(p, "metal", (0.10, 0.460, 0), (0.10, 0.535, 0), 0.008, 6)
    ball(p, "team", (0.10, 0.545, 0), 0.024, 8)


@tijolo
def salvo(p):
    """Três obuses de pé na grade, com a ponta da equipa."""
    pe(p)
    mbox(p, "shell", T(0, 0.160, 0), (0.49, 0.135, 0.245), 0.020, 1)
    for z in (-1, 1):
        mbox(p, "label", T(0, 0.160, z * 0.124), (0.16, 0.060, 0.010), 0.0, 1)
        for x in (-0.190, 0.190):
            mbox(p, "trim", T(x, 0.160, z * 0.124), (0.040, 0.145, 0.014), 0.0, 1)
    for x in (-0.155, 0.0, 0.155):
        lathe(p, "metal", T(x, 0.225, 0), [(0.070, 0.0), (0.070, 0.150), (0.064, 0.160)], 12)
        lathe(p, "dark", T(x, 0.380, 0), [(0.071, 0.0), (0.071, 0.020), (0.062, 0.022)], 12)
        lathe(p, "team", T(x, 0.400, 0), [(0.064, 0.0), (0.058, 0.055), (0.040, 0.105), (0.016, 0.140), (0.0, 0.146)], 12)


@tijolo
def orbita(p):
    """Um planeta no seu berço, com o anel inclinado e duas luas."""
    pe(p)
    lathe(p, "dark", T(0, 0.090, 0), [(0.150, 0.0), (0.140, 0.025), (0.060, 0.050), (0.050, 0.100), (0.095, 0.150)], 14)
    ball(p, "shell", (0, 0.330, 0), 0.142, 16)
    tilt = T(0, 0.330, 0) @ Matrix.Rotation(math.radians(20), 4, "Z") @ Matrix.Rotation(math.radians(-8), 4, "X")
    lathe(p, "team", tilt, [(0.172, -0.010), (0.232, -0.010), (0.232, 0.010), (0.172, 0.010), (0.172, -0.010)], 24)
    lathe(p, "trim", tilt, [(0.238, -0.007), (0.256, -0.007), (0.256, 0.007), (0.238, 0.007), (0.238, -0.007)], 24)
    lathe(p, "rust", tilt, [(0.1435, -0.050), (0.1465, 0.0), (0.1435, 0.050)], 16)
    ball(p, "glow", (0.165, 0.500, 0.02), 0.026, 8)
    ball(p, "hazard", (-0.190, 0.180, 0.05), 0.030, 8)


@tijolo
def broto(p):
    """O jarro redondo de sempre, mais limpo: cerâmica creme com cintas verdes, a janela de seiva, a gola da equipa e, em cima,
    um rebento a sério com a flor dele."""
    pe(p)
    oval = Matrix.Diagonal((1.42, 1.0, 0.94, 1.0))
    body = T(0, 0.090, 0) @ oval
    lathe(p, "trim", body, [(0.088, 0.0), (0.130, 0.035), (0.148, 0.095), (0.146, 0.160), (0.126, 0.220), (0.098, 0.255)], 18)
    for y, r in ((0.045, 0.137), (0.200, 0.137)):
        mring(p, "shell", body @ Matrix.Translation((0, y, 0)), r, 0.011, 18, 4)
    lathe(p, "team", T(0, 0.340, 0) @ oval, [(0.098, 0.0), (0.122, 0.012), (0.124, 0.036), (0.104, 0.048), (0.090, 0.040)], 18)
    lathe(p, "rubber", T(0, 0.372, 0) @ oval, [(0.092, 0.0), (0.0, 0.012)], 14)
    for z in (-1, 1):
        lathe(p, "metal", axis_frame((0, 0.215, z * 0.134), "z" if z > 0 else "-z"), [(0.054, -0.010), (0.054, 0.010), (0.040, 0.014)], 14)
        lathe(p, "glow", axis_frame((0, 0.215, z * 0.134), "z" if z > 0 else "-z"), [(0.041, 0.008), (0.0, 0.014)], 14)
    for k in range(7):
        lamina(p, "shell" if k % 2 else "label", (0, 0.375, 0), 0.35 + k * math.tau / 7, 0.215, 0.105, 1.00, 0.85)
    extruded(p, "trim", deitado(0, 0.500, 0, 8), estrela(7, 0.034, 0.072), 0.012)
    lathe(p, "hazard", T(0, 0.504, 0), [(0.030, 0.0), (0.022, 0.018), (0.0, 0.024)], 10)


@tijolo
def bigorna(p):
    """Uma bigorna a sério, assente num cepo com as faixas de aviso; a mesa é da equipa."""
    pe(p)
    mbox(p, "shell", T(0, 0.150, 0), (0.34, 0.115, 0.215), 0.016, 1)
    for z in (-1, 1):
        for x in (-0.095, 0.0, 0.095):
            extruded(p, "dark", T(x, 0.150, z * 0.109), [(-0.036, -0.045), (-0.004, -0.045), (0.036, 0.045), (0.004, 0.045)], 0.006)
    side = [(-0.150, 0.0), (0.150, 0.0), (0.135, 0.045), (0.062, 0.080), (0.062, 0.120), (0.150, 0.150), (0.150, 0.225), (-0.165, 0.225), (-0.165, 0.160), (-0.062, 0.120), (-0.062, 0.080), (-0.135, 0.045)]
    extruded(p, "dark", T(0, 0.208, 0), side, 0.150)
    horn = axis_frame((0.150, 0.396, 0), "x")
    lathe(p, "metal", horn, [(0.062, 0.0), (0.054, 0.040), (0.030, 0.090), (0.0, 0.116)], 12)
    mbox(p, "team", T(-0.010, 0.446, 0), (0.330, 0.034, 0.178), 0.010, 1)
    mbox(p, "metal", T(-0.205, 0.405, 0), (0.090, 0.050, 0.110), 0.012, 1)
    for x in (-0.120, 0.120):
        for z in (-0.060, 0.060):
            mtube(p, "metal", T(x, 0.250, z), 0.017, 0.018, 6)


@tijolo
def eclipse(p):
    """O eclipse de pé: a lua negra com a coroa violeta, agarrada por garras de prata, e a crista da equipa."""
    pe(p, "rubber")
    mbox(p, "shell", T(0, 0.130, 0), (0.30, 0.080, 0.190), 0.020, 1, taper=(0.72, 0.72))
    disc = axis_frame((0, 0.325, 0), "z")
    lathe(p, "hazard", disc, [(0.0, -0.052), (0.080, -0.046), (0.128, -0.026), (0.136, 0.0), (0.128, 0.026), (0.080, 0.046), (0.0, 0.052)], 20)
    mring(p, "glow", disc, 0.150, 0.015, 24, 5)
    claw = []
    for a in range(200, -21, -20):
        claw.append((0.198 * math.cos(math.radians(a)), 0.198 * math.sin(math.radians(a))))
    inner = [(0.170 * math.cos(math.radians(a)), 0.170 * math.sin(math.radians(a))) for a in range(-14, 195, 20)]
    extruded(p, "trim", T(0, 0.325, 0) @ Matrix.Rotation(math.radians(180), 4, "Z"), claw + inner, 0.060)
    for x, h, t in ((-0.105, 0.080, 24), (0.0, 0.110, 0), (0.105, 0.080, -24)):
        m = T(x, 0.478 - abs(x) * 0.42, 0) @ Matrix.Rotation(math.radians(t), 4, "Z")
        lathe(p, "team", m, [(0.040, 0.0), (0.0, h)], 4, cap_bottom=True)
        lathe(p, "team", m, [(0.0, -0.030), (0.040, 0.0)], 4)
    for x in (-1, 1):
        lathe(p, "shell", T(x * 0.215, 0.090, 0), [(0.036, 0.0), (0.026, 0.110), (0.0, 0.170)], 5)


@tijolo
def rosca(p):
    """A roda dentada de latão a sair da caixa, com o cubo da equipa, e o pistão ao lado."""
    pe(p)
    mbox(p, "shell", T(0, 0.155, 0), (0.48, 0.125, 0.235), 0.024, 1)
    for z in (-1, 1):
        for x in (-0.165, -0.115):
            mbox(p, "dark", T(x, 0.155, z * 0.118), (0.026, 0.080, 0.008), 0.0, 1)

    def roda(cx, cy, r, n, w, turn=0.0):
        pts = []
        for k in range(n):
            for a, rr in ((-0.30, 0.80), (-0.17, 1.0), (0.17, 1.0), (0.30, 0.80)):
                t = math.tau * (k + a) / n + turn
                pts.append((r * rr * math.cos(t), r * rr * math.sin(t)))
        extruded(p, "trim", T(cx, cy, 0), pts, w)
    roda(-0.050, 0.315, 0.175, 11, 0.086)
    for z in (-1, 1):
        face = axis_frame((-0.050, 0.315, z * 0.043), "z" if z > 0 else "-z")
        lathe(p, "metal", face, [(0.108, 0.0), (0.100, 0.010), (0.084, 0.010)], 16)
        lathe(p, "team", face, [(0.076, 0.0), (0.072, 0.026), (0.040, 0.036), (0.0, 0.036)], 14)
        mtube(p, "dark", sub(face, 0, 0.038, 0), 0.022, 0.010, 6)
    roda(0.172, 0.262, 0.078, 8, 0.120, 0.2)
    for z in (-1, 1):
        mtube(p, "metal", axis_frame((0.172, 0.262, z * 0.064), "z"), 0.034, 0.014, 6)


@tijolo
def faisca(p):
    """A bobina de Tesla: o enrolamento, o anel da equipa em cima e a bola acesa; duas pontas ao lado."""
    pe(p)
    mbox(p, "shell", T(0, 0.140, 0), (0.46, 0.095, 0.225), 0.020, 1)
    for z in (-1, 1):
        for i in range(4):
            mbox(p, "glow", T(-0.075 + 0.05 * i, 0.140, z * 0.113), (0.028, 0.044, 0.008), 0.0, 1)
    lathe(p, "dark", T(0, 0.185, 0), [(0.100, 0.0), (0.086, 0.030), (0.052, 0.034), (0.052, 0.210)], 12)
    for k in range(5):
        mring(p, "hazard" if k % 2 else "metal", T(0, 0.236 + k * 0.034, 0), 0.058, 0.014, 10, 3)
    mring(p, "team", T(0, 0.428, 0), 0.098, 0.042, 14, 6)
    lathe(p, "trim", T(0, 0.420, 0), [(0.066, 0.0), (0.060, 0.030), (0.030, 0.050)], 12)
    ball(p, "glow", (0, 0.505, 0), 0.044, 10)
    for x in (-1, 1):
        rod(p, "trim", (x * 0.185, 0.180, 0), (x * 0.185, 0.330, 0), 0.015, 7)
        ball(p, "glow", (x * 0.185, 0.350, 0), 0.030, 6)
        mtube(p, "metal", T(x * 0.185, 0.200, 0), 0.032, 0.020, 8)


@tijolo
def batida(p):
    """A cápsula da médica, deitada no berço: metade branca com a cruz, metade da equipa."""
    pe(p)
    for x in (-0.120, 0.120):
        mbox(p, "metal", T(x, 0.135, 0), (0.050, 0.095, 0.200), 0.012, 1)
    r, y = 0.142, 0.305
    ax = axis_frame((0, y, 0), "x")
    cap = [(r, 0.0), (r, 0.115), (r * 0.94, 0.160), (r * 0.76, 0.205), (r * 0.44, 0.238), (0.0, 0.250)]
    lathe(p, "team", ax, cap, 18)
    lathe(p, "shell", axis_frame((0, y, 0), "-x"), cap, 18)
    mring(p, "metal", ax, r + 0.002, 0.012, 18, 4)
    up = T(-0.110, y + r + 0.002, 0)
    mbox(p, "trim", up, (0.036, 0.022, 0.120), 0.004, 1)
    mbox(p, "trim", up, (0.120, 0.022, 0.036), 0.004, 1)
    for z in (-1, 1):
        f = T(-0.110, y, z * (r + 0.002))
        mbox(p, "trim", f, (0.036, 0.120, 0.022), 0.004, 1)
        mbox(p, "trim", f, (0.120, 0.036, 0.022), 0.004, 1)


@tijolo
def gancho(p):
    """A arca do tesouro entreaberta, a transbordar de ouro, com a tampa da equipa."""
    pe(p)
    mbox(p, "rust", T(0, 0.190, 0.004), (0.46, 0.190, 0.225), 0.014, 1, taper=(1.05, 1.04))
    for x in (-0.170, 0.170):
        mbox(p, "metal", T(x, 0.190, 0.004), (0.042, 0.200, 0.244), 0.0, 1, taper=(1.0, 1.04))
    mbox(p, "metal", T(0, 0.272, 0.004), (0.490, 0.026, 0.244), 0.0, 1)
    R_ = [(0.15, -0.05), (-0.15, 0.03), (0.05, 0.06), (-0.06, -0.04), (0.0, 0.01), (0.10, 0.02), (-0.11, 0.06), (0.17, 0.05), (-0.18, -0.03)]
    lathe(p, "metal", T(0, 0.275, 0.01) @ Matrix.Diagonal((1.95, 1.0, 1.0, 1.0)), [(0.110, 0.0), (0.080, 0.040), (0.030, 0.062), (0.0, 0.066)], 12)
    for k, (x, z) in enumerate(R_):
        mtube(p, "glow", T(x, 0.300 + 0.030 * (1 - abs(x) * 4), z + 0.01) @ Matrix.Rotation(math.radians(20 * (k % 3 - 1)), 4, "X"), 0.026, 0.012, 7)
    arc = [(0.122 * math.cos(math.radians(a)), 0.110 * math.sin(math.radians(a))) for a in range(0, 181, 22)]
    lid = T(0, 0.290, -0.108) @ Matrix.Rotation(math.radians(-52), 4, "X") @ T(0, 0, 0.115) @ Matrix.Rotation(math.radians(90), 4, "Y")
    extruded(p, "team", lid, arc, 0.480)
    for x in (-0.170, 0.170):
        extruded(p, "metal", lid @ T(0, 0, x), [(a * 1.07, b * 1.09) for a, b in arc], 0.042)
    for z in (-1, 1):
        ball(p, "label", (0, 0.225, z * 0.112 + 0.008), 0.040, 8)
        mbox(p, "label", T(0, 0.182, z * 0.116 + 0.008), (0.040, 0.022, 0.034), 0.0, 1)
        for x in (-1, 1):
            mbox(p, "dark", T(x * 0.016, 0.224, z * 0.152 + 0.008), (0.014, 0.016, 0.010), 0.0, 1)


@tijolo
def helio(p):
    """O sol de ouro num pedestal de mármore, com o anel da equipa à volta do núcleo aceso."""
    pe(p)
    mbox(p, "shell", T(0, 0.120, 0), (0.42, 0.060, 0.220), 0.012, 1)
    mbox(p, "shell", T(0, 0.170, 0), (0.28, 0.050, 0.170), 0.012, 1)
    c = T(0, 0.350, 0)
    extruded(p, "trim", c, estrela(12, 0.128, 0.205), 0.040)
    extruded(p, "metal", c @ Matrix.Rotation(math.radians(15), 4, "Z"), estrela(12, 0.110, 0.160), 0.066)
    for z in (-1, 1):
        face = axis_frame((0, 0.350, z * 0.030), "z" if z > 0 else "-z")
        lathe(p, "team", face, [(0.118, 0.0), (0.114, 0.024), (0.080, 0.030), (0.074, 0.020)], 20)
        lathe(p, "glow", face, [(0.078, 0.014), (0.060, 0.038), (0.030, 0.052), (0.0, 0.056)], 16)
    for x in (-1, 1):
        lathe(p, "hazard", T(x * 0.195, 0.150, 0), [(0.034, 0.0), (0.028, 0.050), (0.042, 0.064), (0.0, 0.110)], 8)


@tijolo
def magnus(p):
    """O íman em ferradura, de pontas para cima, com a faísca entre elas."""
    pe(p, "rubber")
    mbox(p, "shell", T(0, 0.135, 0), (0.44, 0.085, 0.220), 0.020, 1, taper=(0.86, 0.80))
    for z in (-1, 1):
        mbox(p, "glow", T(0, 0.130, z * 0.106), (0.22, 0.016, 0.010), 0.0, 1)
    out, inn = 0.172, 0.088
    pts = [(out * math.cos(math.radians(a)), out * math.sin(math.radians(a))) for a in range(180, 361, 18)] + [(out, 0.085), (inn, 0.085)]
    pts += [(inn * math.cos(math.radians(a)), inn * math.sin(math.radians(a))) for a in range(360, 179, -20)] + [(-inn, 0.085), (-out, 0.085)]
    extruded(p, "trim", T(0, 0.335, 0), pts, 0.125)
    extruded(p, "glow", T(0, 0.335, 0), [(x * (0.90 if abs(x) > 0.1 or y < -0.1 else 1.16), y * 0.90 if y < 0 else y - 0.02) for x, y in pts], 0.131)
    for x in (-1, 1):
        mbox(p, "team", T(x * 0.130, 0.448, 0), (0.094, 0.066, 0.136), 0.010, 1)
        mbox(p, "metal", T(x * 0.130, 0.500, 0), (0.090, 0.044, 0.130), 0.008, 1)
    extruded(p, "glow", T(0, 0.485, 0), [(-0.082, 0.010), (-0.030, 0.026), (-0.010, -0.004), (0.036, 0.022), (0.082, 0.000), (0.034, 0.002), (0.002, -0.026), (-0.026, 0.004)], 0.018)


@tijolo
def neon(p):
    """Para os corrompidos, por cima do deles: o fio de néon à volta da base."""
    for s in (-1, 1):
        mbox(p, "glow", T(0, 0.098, s * (D / 2 - 0.012)), (W - 0.010, 0.012, 0.012), 0.0, 1)
        mbox(p, "glow", T(s * (W / 2 - 0.012), 0.098, 0), (0.012, 0.012, D - 0.010), 0.0, 1)


@tijolo
def acelerador(p):
    """O acelerador das paredes (arena_view.gd, build_boosters): o bloco embutido na parede, com as setas a apontar ao campo.
    X ao longo da parede, +Z para o campo; a origem é o contorno do campo, no chão (a face da parede fica a 0,28 dele)."""
    mbox(p, "dark", T(0, 0.335, 0.135), (2.10, 0.670, 0.330), 0.030, 1)
    mbox(p, "dark", T(0, 0.765, 0.085), (2.20, 0.130, 0.440), 0.040, 2)
    mbox(p, "metal", T(0, 0.690, 0.110), (2.14, 0.030, 0.430), 0.0, 1)
    # As setas de cima, para quem vê o campo de longe, e o fio de luz da frente.
    seta = [(-0.160, -0.150), (0.0, 0.030), (0.160, -0.150), (0.160, -0.030), (0.0, 0.150), (-0.160, -0.030)]
    for k in range(5):
        extruded(p, "glow", deitado((k - 2) * 0.355, 0.836, 0.085, 180.0), seta, 0.024)
    mbox(p, "glow", T(0, 0.765, 0.310), (1.86, 0.046, 0.018), 0.0, 1)
    mbox(p, "glow", T(0, 0.300, 0.306), (1.70, 0.090, 0.018), 0.0, 1)
    for x in (-0.68, -0.23, 0.23, 0.68):
        mbox(p, "metal", T(x, 0.350, 0.300), (0.070, 0.520, 0.070), 0.016, 1)
    # Os grampos das pontas, com a bobina de cada lado.
    for x in (-1, 1):
        mbox(p, "shell", T(x * 1.100, 0.440, 0.105), (0.230, 0.880, 0.500), 0.055, 2)
        mbox(p, "trim", T(x * 1.100, 0.440, 0.350), (0.120, 0.560, 0.030), 0.012, 1)
        lathe(p, "metal", T(x * 1.100, 0.870, 0.105), [(0.092, 0.0), (0.092, 0.040), (0.070, 0.055)], 12)
        lathe(p, "glow", T(x * 1.100, 0.920, 0.105), [(0.068, 0.0), (0.060, 0.030), (0.0, 0.040)], 12)


@tijolo
def pino(p):
    """O obstáculo do meio do campo (arena_view.gd, build_obstacles), de raio 0,44: um pino de flippers com a cinta de borracha onde
    a bola bate, o tambor na cor da arena e o fio de luz. A roda de cima é a peça "pino_roda"."""
    o = T(0, 0, 0)
    lathe(p, "dark", o, [(0.0, 0.0), (0.405, 0.0), (0.440, 0.030), (0.440, 0.085), (0.395, 0.125), (0.380, 0.125)], 26)
    lathe(p, "trim", o, [(0.385, 0.110), (0.430, 0.135), (0.452, 0.185), (0.455, 0.225), (0.440, 0.275), (0.390, 0.310), (0.372, 0.310)], 26)
    lathe(p, "shell", o, [(0.378, 0.305), (0.385, 0.330), (0.385, 0.440), (0.362, 0.490), (0.300, 0.520), (0.285, 0.520)], 26)
    lathe(p, "glow", o, [(0.386, 0.362), (0.393, 0.366), (0.393, 0.402), (0.386, 0.406)], 26)
    lathe(p, "metal", o, [(0.300, 0.512), (0.296, 0.548), (0.262, 0.560), (0.248, 0.530), (0.0, 0.530)], 26)
    for k in range(8):
        a = math.tau * k / 8
        m = Matrix.Rotation(a, 4, "Y")
        mbox(p, "metal", m @ T(0, 0.222, 0.438), (0.075, 0.150, 0.046), 0.014, 1)
        lathe(p, "dark", m @ T(0, 0.496, 0.335), [(0.020, 0.0), (0.016, 0.012), (0.0, 0.014)], 6)


@tijolo
def pino_roda(p):
    """A roda que gira no topo do pino: o cubo, três braços e as luzes das pontas."""
    lathe(p, "dark", T(0, 0.528, 0), [(0.105, 0.0), (0.105, 0.050), (0.085, 0.070), (0.0, 0.072)], 18)
    lathe(p, "glow", T(0, 0.600, 0), [(0.060, 0.0), (0.054, 0.018), (0.0, 0.026)], 14)
    for k in range(3):
        m = Matrix.Rotation(math.tau * k / 3, 4, "Y")
        mbox(p, "trim", m @ T(0, 0.560, 0.135), (0.092, 0.040, 0.160), 0.016, 1, taper=(0.74, 1.0))
        mbox(p, "glow", m @ T(0, 0.584, 0.170), (0.040, 0.012, 0.070), 0.0, 1)


def build():
    kit.PARTS.clear()
    for name, fn in TIJOLOS.items():
        kit.part("tijolo_" + name)(fn)
    kit.LOW_DETAIL[:] = []
    objects = kit.build_kit()
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_yup=True, export_texcoords=True, export_materials="EXPORT", export_extras=False,
                              export_apply=True, export_vertex_color="NONE")
    tris = {}
    for name, root in objects.items():
        tris[name] = 0
        for child in root.children:
            child.data.calc_loop_triangles()
            tris[name] += len(child.data.loop_triangles)
    print("TIJOLOS", tris, OUTPUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    build()
