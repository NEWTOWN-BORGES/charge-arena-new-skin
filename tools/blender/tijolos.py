"""Os tijolos dos robôs novos: a muralha de cada um, pensada para a câmara do jogo, que os vê de cima e pequenos.

    python3 tools/blender/tijolos.py        # escreve art/robots/tijolos.glb: peças "tijolo_<robô>"

Todos têm o mesmo pé (0,54 x 0,29) com a faixa da equipa, e a tampa com a moldura da equipa: de cima, a cor diz logo de quem é
a muralha. Dentro da moldura está o que diz de que robô é, numa forma grande. As cores são os papéis de cada robô (roster.json).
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


def moldura(p, y, w=W - 0.02, d=D - 0.02, t=0.034, h=0.034, role="team"):
    """Os quatro lados da tampa, na cor da equipa."""
    for s in (-1, 1):
        mbox(p, role, T(0, y, s * (d - t) / 2), (w, h, t), 0.008, 1)
        mbox(p, role, T(s * (w - t) / 2, y, 0), (t, h, d - 2 * t + 0.01), 0.0, 1)


def deitado(x, y, z, turn=0.0):
    """Um desenho plano visto de cima: o x e o y do contorno ficam no chão, com o cimo para o fundo."""
    return T(x, y, z) @ Matrix.Rotation(math.radians(turn), 4, "Y") @ Matrix.Rotation(math.radians(-90), 4, "X")


def faces(fn):
    for z in (-1, 1):
        fn(z)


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
    """O computador do estudante: caixa creme de cantos redondos, com a cara do BIT no ecrã de cima."""
    pe(p)
    mbox(p, "shell", T(0, 0.235, 0), (0.50, 0.29, 0.255), 0.035, 1)
    for x in (-1, 1):
        for z in (-1, 1):
            mbox(p, "trim", T(x * 0.232, 0.225, z * 0.110), (0.055, 0.25, 0.055), 0.012, 1)
    moldura(p, 0.388)
    mbox(p, "rubber", T(0, 0.386, 0), (0.46, 0.022, 0.205), 0.0, 1)
    for x in (-1, 1):
        mbox(p, "glow", T(x * 0.095, 0.400, -0.022), (0.052, 0.010, 0.074), 0.0, 1)
    mbox(p, "glow", T(0, 0.400, 0.062), (0.090, 0.010, 0.020), 0.0, 1)
    for x in (-1, 1):
        mbox(p, "glow", T(x * 0.055, 0.400, 0.047), (0.024, 0.010, 0.020), 0.0, 1)
    faces(lambda z: (mbox(p, "trim", T(-0.05, 0.215, z * 0.128), (0.26, 0.10, 0.012), 0.0, 1), mbox(p, "hazard", T(0.145, 0.215, z * 0.130), (0.045, 0.045, 0.014), 0.0, 1)))


@tijolo
def salvo(p):
    """O caixote das munições: oito obuses de pé, prontos a servir."""
    pe(p)
    mbox(p, "shell", T(0, 0.215, 0), (0.50, 0.25, 0.255), 0.014, 1)
    for x in (-0.17, 0.17):
        mbox(p, "trim", T(x, 0.215, 0), (0.050, 0.262, 0.270), 0.0, 1)
    faces(lambda z: mbox(p, "label", T(0, 0.215, z * 0.130), (0.17, 0.09, 0.010), 0.0, 1))
    moldura(p, 0.350)
    mbox(p, "rubber", T(0, 0.342, 0), (0.46, 0.022, 0.205), 0.0, 1)
    for i in range(4):
        for s in (-1, 1):
            at = T(-0.165 + i * 0.110, 0.350, s * 0.052)
            lathe(p, "metal", at, [(0.041, 0.0), (0.041, 0.055)], 10)
            lathe(p, "hazard", at, [(0.041, 0.055), (0.030, 0.090), (0.012, 0.112), (0.0, 0.114)], 10)


@tijolo
def orbita(p):
    """O planetário de bolso: um planeta com o seu anel, a sair de uma cápsula violeta."""
    pe(p)
    mbox(p, "shell", T(0, 0.225, 0), (0.50, 0.27, 0.255), 0.045, 1)
    for x in (-0.215, 0.215):
        mbox(p, "trim", T(x, 0.225, 0), (0.045, 0.20, 0.268), 0.012, 1)
    faces(lambda z: mbox(p, "glow", T(0, 0.225, z * 0.130), (0.20, 0.022, 0.010), 0.0, 1))
    moldura(p, 0.366)
    mbox(p, "rust", T(0, 0.360, 0), (0.46, 0.020, 0.205), 0.0, 1)
    ball(p, "hazard", (0, 0.400, 0), 0.082, 14)
    ring = T(0, 0.405, 0) @ Matrix.Rotation(math.radians(16), 4, "Z")
    lathe(p, "trim", ring, [(0.104, -0.006), (0.138, -0.006), (0.138, 0.006), (0.104, 0.006), (0.104, -0.006)], 22)
    for x, z in ((-0.185, -0.055), (0.185, 0.055), (-0.17, 0.065), (0.18, -0.062)):
        ball(p, "glow", (x, 0.375, z), 0.013, 6)


@tijolo
def broto(p):
    """A floreira: barro, terra e uma planta com a flor dele."""
    pe(p)
    mbox(p, "hazard", T(0, 0.205, 0), (0.47, 0.22, 0.225), 0.018, 1, taper=(1.08, 1.12))
    faces(lambda z: mbox(p, "trim", T(0, 0.205, z * 0.124), (0.17, 0.095, 0.012), 0.0, 1))
    moldura(p, 0.330, t=0.040, h=0.044)
    mbox(p, "rubber", T(0, 0.325, 0), (0.45, 0.024, 0.20), 0.0, 1)
    for cx, turn in ((-0.120, 0.3), (0.120, 1.1)):
        for k in range(6):
            lamina(p, "shell" if k % 2 else "label", (cx, 0.330, 0), turn + k * math.tau / 6, 0.150, 0.082, 0.95, 0.80)
    for cx in (-0.120, 0.120):
        extruded(p, "trim", deitado(cx, 0.418, 0, 12 * cx), estrela(6, 0.030, 0.062), 0.010)
        lathe(p, "metal", T(cx, 0.420, 0), [(0.026, 0.0), (0.020, 0.016), (0.0, 0.020)], 8)


@tijolo
def bigorna(p):
    """O lingote do estaleiro, com a bigorna em relevo e as faixas de aviso."""
    pe(p)
    mbox(p, "trim", T(0, 0.150, 0), (0.51, 0.13, 0.265), 0.014, 1)
    mbox(p, "shell", T(0, 0.275, 0), (0.50, 0.14, 0.255), 0.020, 1, taper=(0.95, 0.92))
    for x in (-0.17, 0.0, 0.17):
        faces(lambda z, x=x: extruded(p, "hazard", T(x, 0.150, z * 0.134), [(-0.055, -0.055), (-0.005, -0.055), (0.055, 0.055), (0.005, 0.055)], 0.008))
    moldura(p, 0.352, 0.50, 0.255)
    mbox(p, "dark", T(0, 0.346, 0), (0.44, 0.020, 0.195), 0.0, 1)
    shape = [(-0.150, 0.062), (0.095, 0.062), (0.175, 0.040), (0.095, 0.004), (0.045, -0.012), (0.045, -0.036), (0.090, -0.050), (0.090, -0.074), (-0.090, -0.074), (-0.090, -0.050), (-0.045, -0.036), (-0.045, -0.012), (-0.150, 0.014)]
    extruded(p, "metal", deitado(0, 0.372, 0), shape, 0.036)
    for x in (-1, 1):
        for z in (-1, 1):
            mtube(p, "metal", T(x * 0.232, 0.372, z * 0.110), 0.016, 0.014, 6)


@tijolo
def eclipse(p):
    """A pedra do eclipse: obsidiana lapidada, com a lua crescente de prata a arder em violeta."""
    pe(p, "rubber")
    mbox(p, "shell", T(0, 0.230, 0), (0.50, 0.28, 0.255), 0.040, 1, taper=(0.92, 0.88))
    faces(lambda z: extruded(p, "glow", T(0, 0.225, z * 0.126), [(-0.012, -0.09), (0.012, -0.09), (0.030, 0.0), (0.012, 0.09), (-0.012, 0.09), (-0.030, 0.0)], 0.010))
    for x in (-1, 1):
        mbox(p, "trim", T(x * 0.236, 0.210, 0), (0.024, 0.20, 0.10), 0.008, 1)
    moldura(p, 0.376, 0.49, 0.25)
    mbox(p, "rubber", T(0, 0.370, 0), (0.43, 0.020, 0.19), 0.0, 1)
    mtube(p, "glow", T(0, 0.383, 0), 0.066, 0.008, 18)
    outer = [(0.090 * math.cos(math.radians(a)), 0.090 * math.sin(math.radians(a))) for a in range(40, 321, 20)]
    inner = [(0.036 + 0.070 * math.cos(math.radians(a)), 0.070 * math.sin(math.radians(a))) for a in range(300, 59, -20)]
    extruded(p, "trim", deitado(0, 0.394, 0), outer + inner, 0.022)


@tijolo
def rosca(p):
    """A caixa de velocidades: a roda dentada de latão à vista, com o parafuso no meio."""
    pe(p)
    mbox(p, "shell", T(0, 0.225, 0), (0.50, 0.27, 0.255), 0.020, 1)
    faces(lambda z: [mbox(p, "dark", T(x, 0.225, z * 0.129), (0.060, 0.14, 0.010), 0.0, 1) for x in (-0.13, -0.04, 0.05, 0.14)])
    moldura(p, 0.366)
    mbox(p, "dark", T(0, 0.360, 0), (0.46, 0.020, 0.205), 0.0, 1)
    for cx, r, n, turn in ((-0.085, 0.092, 10, 0), (0.105, 0.068, 8, 14)):
        pts = []
        for k in range(n):
            for a, rr in ((-0.30, 0.80), (-0.18, 1.0), (0.18, 1.0), (0.30, 0.80)):
                t = math.tau * (k + a) / n
                pts.append((r * rr * math.cos(t), r * rr * math.sin(t)))
        extruded(p, "trim", deitado(cx, 0.384, 0, turn), pts, 0.030)
        mtube(p, "metal", T(cx, 0.402, 0), r * 0.40, 0.016, 6)
        mtube(p, "dark", T(cx, 0.412, 0), r * 0.18, 0.006, 8)


@tijolo
def faisca(p):
    """A bateria: duas bobinas a carregar e o raio aceso no meio."""
    pe(p)
    mbox(p, "shell", T(0, 0.225, 0), (0.50, 0.27, 0.255), 0.022, 1)
    for x in (-1, 1):
        mbox(p, "trim", T(x * 0.215, 0.225, 0), (0.050, 0.285, 0.268), 0.012, 1)
    faces(lambda z: [mbox(p, "glow", T(-0.105 + 0.07 * i, 0.225, z * 0.129), (0.042, 0.10, 0.010), 0.0, 1) for i in range(4)])
    moldura(p, 0.372)
    mbox(p, "rubber", T(0, 0.366, 0), (0.46, 0.020, 0.205), 0.0, 1)
    extruded(p, "glow", deitado(0, 0.388, 0), [(-0.030, 0.092), (0.045, 0.092), (0.012, 0.020), (0.058, 0.020), (-0.028, -0.096), (-0.004, -0.014), (-0.052, -0.014)], 0.022)
    for x in (-1, 1):
        lathe(p, "metal", T(x * 0.150, 0.370, 0), [(0.052, 0.0), (0.052, 0.020), (0.034, 0.028), (0.046, 0.046), (0.030, 0.056), (0.038, 0.074), (0.0, 0.086)], 12)
        mring(p, "hazard", T(x * 0.150, 0.394, 0), 0.044, 0.008, 12, 4)


@tijolo
def batida(p):
    """O estojo de primeiros socorros: branco, com a cruz e a pega."""
    pe(p)
    mbox(p, "shell", T(0, 0.225, 0), (0.50, 0.27, 0.255), 0.040, 1)
    mbox(p, "metal", T(0, 0.262, 0), (0.506, 0.016, 0.262), 0.0, 1)
    faces(lambda z: [mbox(p, "dark", T(x, 0.262, z * 0.134), (0.044, 0.052, 0.014), 0.0, 1) for x in (-0.15, 0.15)])
    moldura(p, 0.366)
    mbox(p, "shell", T(0, 0.362, 0), (0.46, 0.022, 0.205), 0.0, 1)
    mbox(p, "trim", T(0, 0.384, 0), (0.066, 0.034, 0.180), 0.008, 1)
    mbox(p, "trim", T(0, 0.384, 0), (0.180, 0.034, 0.066), 0.008, 1)
    for x in (-1, 1):
        mtube(p, "glow", T(x * 0.165, 0.380, 0), 0.026, 0.016, 10)


@tijolo
def gancho(p):
    """A arca do tesouro: madeira, cintas de latão e a tampa em abóbada."""
    pe(p)
    mbox(p, "rust", T(0, 0.185, 0), (0.50, 0.19, 0.250), 0.010, 1)
    arc = [(0.128 * math.cos(math.radians(a)), 0.128 * math.sin(math.radians(a)) * 0.86) for a in range(0, 181, 20)]
    lid = T(0, 0.280, 0) @ Matrix.Rotation(math.radians(90), 4, "Y")
    extruded(p, "hazard", lid, arc, 0.495)
    for x in (-0.205, 0.205):
        extruded(p, "metal", T(x, 0.280, 0) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(a * 1.07, b * 1.07) for a, b in arc], 0.050)
        mbox(p, "metal", T(x, 0.185, 0), (0.050, 0.19, 0.262), 0.0, 1)
    extruded(p, "team", T(0, 0.280, 0) @ Matrix.Rotation(math.radians(90), 4, "Y"), [(a * 1.06, b * 1.06) for a, b in arc], 0.165)
    mbox(p, "team", T(0, 0.284, 0), (0.505, 0.022, 0.262), 0.0, 1)
    faces(lambda z: (mbox(p, "metal", T(0, 0.255, z * 0.136), (0.080, 0.095, 0.018), 0.008, 1), mbox(p, "dark", T(0, 0.245, z * 0.146), (0.020, 0.034, 0.006), 0.0, 1)))
    ball(p, "label", (0, 0.400, 0.006), 0.034, 8)
    mbox(p, "label", T(0, 0.392, 0.044), (0.036, 0.014, 0.022), 0.0, 1)


@tijolo
def helio(p):
    """O marco do templo: pedra clara com o sol de ouro em relevo."""
    pe(p)
    mbox(p, "shell", T(0, 0.225, 0), (0.49, 0.27, 0.250), 0.014, 1)
    for x in (-1, 1):
        for z in (-1, 1):
            mtube(p, "shell", T(x * 0.232, 0.225, z * 0.112), 0.026, 0.27, 10)
            mbox(p, "trim", T(x * 0.232, 0.108, z * 0.112), (0.062, 0.030, 0.062), 0.0, 1)
    faces(lambda z: extruded(p, "trim", T(0, 0.225, z * 0.128), estrela(8, 0.040, 0.075), 0.010))
    moldura(p, 0.372)
    mbox(p, "hazard", T(0, 0.366, 0), (0.46, 0.020, 0.205), 0.0, 1)
    extruded(p, "trim", deitado(0, 0.384, 0), estrela(12, 0.058, 0.098), 0.022)
    lathe(p, "glow", T(0, 0.392, 0), [(0.052, 0.0), (0.046, 0.014), (0.0, 0.022)], 16)


@tijolo
def magnus(p):
    """O bloco do hangar: aço negro com o íman em ferradura."""
    pe(p, "rubber")
    mbox(p, "shell", T(0, 0.225, 0), (0.50, 0.27, 0.255), 0.016, 1, taper=(0.96, 0.94))
    faces(lambda z: mbox(p, "glow", T(0, 0.225, z * 0.128), (0.30, 0.018, 0.010), 0.0, 1))
    for x in (-1, 1):
        mbox(p, "trim", T(x * 0.215, 0.200, 0), (0.060, 0.22, 0.272), 0.012, 1)
    moldura(p, 0.368, 0.505, 0.262)
    mbox(p, "rubber", T(0, 0.362, 0), (0.45, 0.020, 0.20), 0.0, 1)
    outer = [(0.088 * math.cos(math.radians(a)) - 0.040, 0.082 * math.sin(math.radians(a))) for a in range(90, 271, 20)]
    inner = [(0.044 * math.cos(math.radians(a)) - 0.040, 0.040 * math.sin(math.radians(a))) for a in range(270, 89, -20)]
    m = deitado(0, 0.386, 0)
    extruded(p, "glow", m, outer + [(0.045, -0.082), (0.045, -0.040)] + inner + [(0.045, 0.040), (0.045, 0.082)], 0.030)
    for s in (-1, 1):
        mbox(p, "metal", T(0.082, 0.386, s * 0.061), (0.075, 0.032, 0.043), 0.0, 1)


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
