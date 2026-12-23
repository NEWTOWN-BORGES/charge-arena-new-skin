"""O drone da abilidade DRONE (powers.gd): paira do outro lado do arco e copia cada bala do robô.

    python3 tools/blender/drone.py        # escreve art/robots/drone.glb: drone_corpo, drone_helice e drone_canhao

Vê-se de cima e pequeno: o que conta é a cruz dos quatro anéis na cor da equipa, a cúpula clara e o olho aceso à frente.
As hélices (drone_helice) e o canhão (drone_canhao) são peças à parte, que arena_view.gd põe a girar e a recuar.
Unidades do Godot: Y para cima, frente -Z."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
from mathutils import Matrix  # noqa: E402

import robot_kit as kit  # noqa: E402  (prepara o mech_kit)
from mech_cast import T, ball, extruded  # noqa: E402
from mech_kit import axis_frame, dome, lathe, mbox, mring, mtube, rod  # noqa: E402

OUTPUT = kit.ROOT / "art" / "robots" / "drone.glb"
HUB = 0.335           # do centro ao eixo de cada hélice
DUCT = 0.185          # o raio de cada anel
PIECES = {}


def piece(fn):
    PIECES[fn.__name__] = fn
    return fn


@piece
def corpo(p):
    lathe(p, "dark", T(0, 0, 0), [(0.0, -0.130), (0.095, -0.130), (0.165, -0.085), (0.205, -0.030)], 28)
    lathe(p, "team", T(0, 0, 0), [(0.200, -0.036), (0.222, -0.028), (0.226, 0.006), (0.214, 0.022), (0.200, 0.022)], 28)
    lathe(p, "shell", T(0, 0, 0), [(0.208, 0.020), (0.202, 0.052), (0.176, 0.092), (0.128, 0.122), (0.074, 0.134)], 28)
    lathe(p, "trim", T(0, 0, 0), [(0.078, 0.130), (0.072, 0.150), (0.046, 0.158), (0.040, 0.150)], 20)
    dome(p, "glow", T(0, 0.146, 0), 0.040, 0.022, 14, 4)
    # Os painéis da cúpula: quatro frisos escuros e as saídas de ar atrás.
    for k in range(4):
        turn = Matrix.Rotation(math.radians(90 * k), 4, "Y")
        mbox(p, "dark", turn @ T(0, 0.098, 0.150) @ Matrix.Rotation(math.radians(38), 4, "X"), (0.012, 0.010, 0.110), 0.0, 1)
    for x in (-0.050, 0.0, 0.050):
        mbox(p, "rubber", T(x, 0.050, 0.196) @ Matrix.Rotation(math.radians(20), 4, "X"), (0.030, 0.034, 0.018), 0.004, 1)
    # O olho: uma lente grande num aro de metal, virada para a frente.
    eye = axis_frame((0, 0.034, -0.188), "-z")
    lathe(p, "metal", eye, [(0.092, -0.030), (0.096, 0.012), (0.080, 0.030), (0.066, 0.022)], 22)
    lathe(p, "rubber", eye, [(0.070, 0.016), (0.048, 0.022), (0.0, 0.022)], 20)
    dome(p, "glow", axis_frame((0, 0.034, -0.206), "-z"), 0.046, 0.030, 16, 4)
    mbox(p, "trim", T(0, 0.128, -0.176) @ Matrix.Rotation(math.radians(-24), 4, "X"), (0.150, 0.018, 0.070), 0.007, 1, taper=(0.86, 0.9))
    for k in range(4):
        # Os braços, os motores e os anéis: a cruz que se lê de cima.
        a = math.radians(45 + 90 * k)
        c, s = math.cos(a), math.sin(a)
        turn = Matrix.Rotation(-a, 4, "Y")
        mbox(p, "metal", turn @ T(0.245, 0.004, 0), (0.150, 0.034, 0.052), 0.008, 1)
        mbox(p, "hazard", turn @ T(0.205, 0.024, 0), (0.030, 0.012, 0.054), 0.0, 1)
        at = (c * HUB, 0.0, s * HUB)
        mtube(p, "dark", T(at[0], 0.0, at[2]), 0.044, 0.078, 14, bevel=0.008)
        mtube(p, "trim", T(at[0], -0.044, at[2]), 0.030, 0.020, 12)
        lathe(p, "team", T(*at), [(DUCT - 0.012, -0.034), (DUCT + 0.014, -0.030), (DUCT + 0.022, 0.000), (DUCT + 0.014, 0.030), (DUCT - 0.012, 0.034), (DUCT - 0.012, -0.034)], 26)
        lathe(p, "glow", T(*at), [(DUCT - 0.011, 0.028), (DUCT + 0.004, 0.036), (DUCT - 0.002, 0.040), (DUCT - 0.014, 0.036)], 26)
        for spoke in range(3):
            b = a + math.radians(60 + 120 * spoke)
            rod(p, "metal", (at[0] + math.cos(b) * 0.036, -0.020, at[2] + math.sin(b) * 0.036), (at[0] + math.cos(b) * (DUCT - 0.006), -0.016, at[2] + math.sin(b) * (DUCT - 0.006)), 0.0085, 6)
    # Os patins, a antena e o encaixe do canhão.
    for x in (-1, 1):
        rod(p, "metal", (x * 0.135, -0.235, -0.150), (x * 0.135, -0.235, 0.150), 0.011, 8)
        for z in (-0.085, 0.085):
            rod(p, "metal", (x * 0.135, -0.235, z), (x * 0.100, -0.095, z * 0.7), 0.009, 6)
        for z in (-0.150, 0.150):
            ball(p, "rubber", (x * 0.135, -0.235, z), 0.016, 8)
    rod(p, "metal", (0.060, 0.140, 0.070), (0.085, 0.262, 0.105), 0.006, 6)
    ball(p, "glow", (0.085, 0.268, 0.105), 0.017, 10)
    mbox(p, "dark", T(0, -0.140, -0.020), (0.080, 0.050, 0.120), 0.012, 1)


@piece
def helice(p):
    """Quatro pás com a ponta acesa: a girar, desenham um círculo de luz."""
    lathe(p, "metal", T(0, 0.036, 0), [(0.030, 0.0), (0.028, 0.018), (0.014, 0.034), (0.0, 0.038)], 14)
    for k in range(4):
        m = Matrix.Rotation(math.radians(90 * k), 4, "Y") @ T(0.088, 0.050, 0) @ Matrix.Rotation(math.radians(16), 4, "X")
        extruded(p, "dark", m @ Matrix.Rotation(math.radians(90), 4, "X"), [(-0.066, -0.012), (0.040, -0.026), (0.058, -0.016), (0.058, 0.014), (0.040, 0.020), (-0.066, 0.010)], 0.006)
        mbox(p, "glow", m @ T(0.062, 0, 0), (0.018, 0.009, 0.030), 0.0, 1)


@piece
def canhao(p):
    """O canhão curto, da raiz (0, 0, 0) para a frente (-Z)."""
    along = lambda z: axis_frame((0, 0, z), "-z")
    mtube(p, "dark", along(-0.050), 0.046, 0.120, 14, bevel=0.008)
    mtube(p, "metal", along(-0.190), 0.026, 0.190, 12)
    for z in (-0.130, -0.165, -0.200):
        mring(p, "trim", along(z), 0.034, 0.007, 14, 5)
    lathe(p, "team", along(-0.262), [(0.028, 0.0), (0.042, 0.006), (0.042, 0.040), (0.030, 0.048), (0.022, 0.042)], 14)
    dome(p, "glow", along(-0.296), 0.022, 0.010, 12, 3)


def build():
    kit.PARTS.clear()
    for name, fn in PIECES.items():
        kit.part("drone_" + name)(fn)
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
    print("DRONE", tris, OUTPUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    build()
