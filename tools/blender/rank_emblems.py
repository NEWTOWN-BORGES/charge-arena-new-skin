"""Os emblemas do RANQUEADO: um brasão de sucata e peças de robô por escalão, cada vez mais rico.

Ferro (chapa de sucata ferrugenta, parafusos, um varão torto e o visor aceso dos robôs, que todos
mantêm ao meio), Bronze,
Prata, Ouro, Platina, Esmeralda, Diamante, Mestre, Grão-Mestre, Desafiante e Soberano: a cada
escalão juntam-se peças (a engrenagem atrás, as lâminas, as asas de placas, a coroa, a gema, os
cristais, os raios e a auréola) e o metal melhora. O Soberano, o último, é o Raio Solar: o disco do
sol com os raios, as asas de penas de ouro do HÉLIO e o sol da equipa no cimo. Coordenadas do Godot: Y para cima, o emblema de
frente para -Z, com cerca de 1 m de altura.

Saídas:
- art/ui/ranked/emblems.glb: um nó por escalão (Emblem_<id>) e, dentro, um nó por peça; o jogo faz
  voar as peças da sucata para os seus lugares quando se sobe de escalão;
- art/ui/ranked/emblem_<id>.png (384 px, fundo transparente): o lobby, a placa e os resultados.

Uso: python3 tools/blender/rank_emblems.py [--png] [--only id]
"""
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from mech_kit import at, frame, lathe, mbox, mring, mtube, rod, sub  # noqa: E402
from mech_cast import ball, extruded, feather, raio_solar  # noqa: E402
from bit_arms import gear  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "ui" / "ranked"
CONVERT = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Godot -> Blender
FRONT = (0.0, 0.0, -1.0)
MIRX = Matrix.Scale(-1, 4, Vector((1, 0, 0)))           # o lado esquerdo é o direito ao espelho

# As cores e o acabamento de cada escalão: o metal principal, o friso, o néon e a gema.
TIERS = [
    {"id": "ferro", "metal": (0.16, 0.165, 0.18), "rough": 0.75, "trim": (0.3, 0.29, 0.27), "glow": (0.6, 0.66, 0.72), "gem": None},
    {"id": "bronze", "metal": (0.55, 0.3, 0.14), "rough": 0.4, "trim": (0.38, 0.2, 0.1), "glow": (1.0, 0.62, 0.32), "gem": None},
    {"id": "prata", "metal": (0.58, 0.62, 0.68), "rough": 0.3, "trim": (0.32, 0.36, 0.42), "glow": (0.75, 0.88, 1.0), "gem": None},
    {"id": "ouro", "metal": (1.0, 0.74, 0.28), "rough": 0.2, "trim": (0.85, 0.55, 0.15), "glow": (1.0, 0.85, 0.35), "gem": None},
    {"id": "platina", "metal": (0.5, 0.83, 0.8), "rough": 0.22, "trim": (0.85, 0.92, 0.95), "glow": (0.35, 1.0, 0.9), "gem": None},
    {"id": "esmeralda", "metal": (0.03, 0.42, 0.2), "rough": 0.28, "metallic": 0.55, "trim": (0.78, 0.88, 0.82), "glow": (0.25, 1.0, 0.55), "gem": (0.05, 0.95, 0.4)},
    {"id": "diamante", "metal": (0.42, 0.66, 0.95), "rough": 0.16, "metallic": 0.45, "trim": (0.92, 0.96, 1.0), "glow": (0.5, 0.8, 1.0), "gem": (0.55, 0.85, 1.0)},
    {"id": "mestre", "metal": (0.42, 0.3, 0.62), "rough": 0.24, "trim": (0.85, 0.8, 0.95), "glow": (0.75, 0.45, 1.0), "gem": (0.6, 0.25, 1.0)},
    {"id": "grao_mestre", "metal": (0.45, 0.07, 0.1), "rough": 0.26, "trim": (0.12, 0.1, 0.12), "glow": (1.0, 0.25, 0.3), "gem": (1.0, 0.1, 0.18)},
    {"id": "desafiante", "metal": (1.0, 0.78, 0.32), "rough": 0.18, "trim": (0.15, 0.32, 0.75), "glow": (0.4, 0.75, 1.0), "gem": (0.25, 0.55, 1.0)},
    {"id": "soberano", "metal": (0.95, 0.91, 0.82), "rough": 0.28, "metallic": 0.15, "trim": (1.0, 0.7, 0.22), "glow": (1.0, 0.84, 0.42), "gem": (1.0, 0.9, 0.6)},
]


class Emblem:
    """Junta a geometria de um emblema por peça e por papel: cada peça é um nó que voa sozinho."""

    def __init__(self, tid):
        self.tid = tid
        self.piece = "chassis"
        self.meshes = {}

    def at(self, piece):
        self.piece = piece
        return self

    def add(self, role, bm, matrix):
        m = CONVERT @ matrix
        for v in bm.verts:
            v.co = m.to_3x3() @ v.co + m.translation
        if matrix.to_3x3().determinant() < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        key = (self.piece, role)
        if key not in self.meshes:
            self.meshes[key] = bpy.data.meshes.new(f"{self.tid}__{self.piece}__{role}")
        target = self.meshes[key]
        acc = bmesh.new()
        acc.from_mesh(target)
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        acc.from_mesh(tmp)
        acc.to_mesh(target)
        acc.free()
        bm.free()
        bpy.data.meshes.remove(tmp)


def materials(tier):
    out = {}

    def mat(name, color, metallic, rough, emission=None, strength=0.0):
        m = bpy.data.materials.new(f"{tier['id']}_{name}")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Metallic"].default_value = metallic
        b.inputs["Roughness"].default_value = rough
        if emission:
            b.inputs["Emission Color"].default_value = (*emission, 1)
            b.inputs["Emission Strength"].default_value = strength
        return m
    out["metal"] = mat("metal", tier["metal"], float(tier.get("metallic", 1.0)), tier["rough"])
    out["trim"] = mat("trim", tier["trim"], 1.0, 0.3)
    out["dark"] = mat("dark", (0.06, 0.06, 0.07), 0.6, 0.45)
    out["glow"] = mat("glow", tier["glow"], 0.0, 0.4, tier["glow"], 4.0)
    out["rust"] = mat("rust", (0.42, 0.2, 0.08), 0.3, 0.9)
    gem = tier["gem"] or tier["glow"]
    out["gem"] = mat("gem", gem, 0.2, 0.08, gem, 1.6)
    return out


# ======================================================================================
# As peças
# ======================================================================================
def plate_outline(shape):
    """O contorno da chapa (x, y) de cada forma, à volta da origem."""
    if shape == "scrap":
        return [(-0.3, 0.27), (0.05, 0.33), (0.31, 0.24), (0.34, -0.06), (0.2, -0.32), (-0.04, -0.36), (-0.28, -0.24), (-0.36, 0.02)]
    if shape == "heater":
        return [(-0.32, 0.32), (0.32, 0.32), (0.32, 0.02), (0.22, -0.22), (0.0, -0.4), (-0.22, -0.22), (-0.32, 0.02)]
    if shape == "chevron":
        return [(-0.33, 0.24), (0.0, 0.38), (0.33, 0.24), (0.33, -0.06), (0.2, -0.28), (0.0, -0.42), (-0.2, -0.28), (-0.33, -0.06)]
    if shape == "diamond":
        return [(0.0, 0.44), (0.3, 0.16), (0.34, -0.06), (0.0, -0.46), (-0.34, -0.06), (-0.3, 0.16)]
    if shape == "blade":
        return [(-0.26, 0.3), (0.0, 0.46), (0.26, 0.3), (0.38, 0.0), (0.2, -0.3), (0.0, -0.48), (-0.2, -0.3), (-0.38, 0.0)]
    if shape == "sun":
        return [(0.36 * math.cos(math.radians(a)), 0.36 * math.sin(math.radians(a))) for a in range(0, 360, 15)]
    r = 0.36
    return [(r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in range(90, 450, 60)]


def scaled(pts, k):
    return [(x * k, y * k) for x, y in pts]


def chassis(e, shape):
    """A chapa do brasão com o friso à volta e os parafusos de porca sextavada."""
    pts = plate_outline(shape)
    e.at("chassis")
    extruded(e, "metal", Matrix.Translation((0, 0, 0)), pts, 0.07)
    extruded(e, "trim", Matrix.Translation((0, 0, 0.012)), scaled(pts, 1.08), 0.05)
    e.at("bolts")
    for x, y in pts[::2]:
        lathe(e, "trim", frame((x * 0.82, y * 0.82, -0.04), FRONT), [(0.0, 0.0), (0.026, 0.0), (0.026, 0.018), (0.0, 0.022)], 6)


def visor(e, width=0.36, height=0.2):
    """O visor aceso dos robôs: a cara escura em hexágono largo e os dois olhos de luz."""
    e.at("visor")
    w, h = width / 2, height / 2
    face = [(-w, h * 0.6), (-w * 0.6, h), (w * 0.6, h), (w, h * 0.6), (w, -h * 0.6), (w * 0.6, -h), (-w * 0.6, -h), (-w, -h * 0.6)]
    extruded(e, "dark", Matrix.Translation((0, 0.0, -0.05)), face, 0.04)
    extruded(e, "trim", Matrix.Translation((0, 0.0, -0.035)), scaled(face, 1.12), 0.03)
    e.at("eyes")
    for s in (-1, 1):
        eye = [(-0.05, 0.03), (0.05, 0.03), (0.06, 0.0), (0.05, -0.03), (-0.05, -0.03), (-0.06, 0.0)]
        extruded(e, "glow", Matrix.Translation((s * w * 0.45, h * 0.05, -0.075)), eye, 0.02)


def scrap_bits(e):
    """O Ferro é sucata: manchas de ferrugem, uma chapa remendada e um varão torto por cima."""
    e.at("rust")
    for (x, y), k in (((-0.17, 0.15), 1.0), ((0.2, -0.17), 0.8), ((-0.05, -0.27), 0.6)):
        blob = [(0.06 * k, 0.0), (0.03 * k, 0.05 * k), (-0.04 * k, 0.04 * k), (-0.06 * k, -0.01 * k), (-0.02 * k, -0.05 * k), (0.04 * k, -0.04 * k)]
        extruded(e, "rust", Matrix.Translation((x, y, -0.04)), blob, 0.012)
    e.at("patch")
    extruded(e, "trim", Matrix.Translation((0.2, 0.17, -0.045)) @ Matrix.Rotation(0.3, 4, "Z"), [(-0.08, -0.05), (0.08, -0.05), (0.08, 0.05), (-0.08, 0.05)], 0.015)
    e.at("rod")
    rod(e, "dark", (-0.28, 0.3, -0.02), (-0.05, 0.42, -0.02), 0.016, 8)
    rod(e, "dark", (-0.05, 0.42, -0.02), (0.18, 0.36, -0.02), 0.016, 8)


def back_gear(e, radius, teeth):
    """A engrenagem atrás do brasão."""
    e.at("gear")
    m = frame((0, 0.02, 0.06), (0, 0, 1), front=(0, 1, 0))
    gear(e, m, radius, teeth, 0.05, role="trim", hub_role="dark", bolt_count=0)


def side_blades(e, length=0.3):
    """Duas lâminas curtas de lado, a sair da chapa (a esquerda é a direita ao espelho)."""
    pts = [(0.0, -0.05), (length, -0.02), (length + 0.08, 0.04), (length * 0.5, 0.05), (0.0, 0.05)]
    for side in (-1, 1):
        e.at("blade_l" if side < 0 else "blade_r")
        m = Matrix.Translation((0.3, -0.02, 0.0))
        extruded(e, "trim", m if side > 0 else MIRX @ m, pts, 0.03)


def wings(e, count, span, sharp=False):
    """As asas de placas, de cada lado: penas de metal em leque com o friso e o néon."""
    for side in (-1, 1):
        for k in range(count):
            e.at(f"wing_{'l' if side < 0 else 'r'}{k}")
            ang = math.radians(10 + k * (70.0 / max(1, count - 1)))
            ln = span * (1.0 - 0.12 * k)
            w = 0.075 if not sharp else 0.06
            pts = [(0.0, -w), (ln * 0.75, -w * 0.7), (ln, 0.0), (ln * 0.75, w * 0.9), (0.0, w)] if not sharp else \
                  [(0.0, -w), (ln, -0.01), (ln * 0.6, w), (0.0, w)]
            right = Matrix.Translation((0.3, 0.06 + 0.02 * k, 0.03 + 0.008 * k)) @ Matrix.Rotation(ang, 4, "Z")
            m = right if side > 0 else MIRX @ right
            extruded(e, "metal", m, pts, 0.03)
            rod(e, "glow", at(m, 0.05, 0.0, -0.02), at(m, ln * 0.7, 0.0, -0.02), 0.008, 6)
            rod(e, "trim", at(m, 0.0, -w, -0.016), at(m, ln * 0.75, -w * 0.7, -0.016), 0.01, 6)


def crown(e, points, height=0.18):
    e.at("crown")
    n = points
    for k in range(n):
        x = (k - (n - 1) / 2) * 0.1
        h = height * (1.0 - 0.25 * abs(k - (n - 1) / 2) / max(1, (n - 1) / 2))
        pts = [(-0.04, 0.0), (0.04, 0.0), (0.0, h)]
        extruded(e, "trim", Matrix.Translation((x, 0.34, -0.01)), pts, 0.04)
        ball(e, "glow", (x, 0.34 + h + 0.01, -0.01), 0.018, 8)
    mbox(e, "trim", Matrix.Translation((0, 0.35, -0.01)), (0.1 * n + 0.06, 0.04, 0.05), 0.008)


def gem_core(e, size=0.12, sides=8):
    """A gema por cima do visor (os olhos ficam sempre ao meio), facetada, com o aro aceso."""
    e.at("gem")
    k = size / 0.13 * 0.62
    m = frame((0, 0.22, -0.05), FRONT)
    lathe(e, "gem", m, [(0.0, -0.04), (0.11 * k, -0.02), (0.12 * k, 0.02), (0.07 * k, 0.07), (0.0, 0.09)], sides)
    mring(e, "glow", frame((0, 0.22, -0.045), FRONT), 0.135 * k, 0.01, 32, 4)


def crystals(e, count):
    e.at("crystals")
    for k in range(count):
        a = math.radians(90 + (k - (count - 1) / 2) * 24)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        base = Vector((0, 0.05, 0.02)) + d * 0.36
        ln = 0.3 if k == (count - 1) // 2 else 0.22 - 0.02 * abs(k - (count - 1) / 2)
        lathe(e, "gem", frame(base, d), [(0.0, 0.0), (0.065, 0.05), (0.0, ln)], 4)


def rays(e, count, r0=0.42, r1=0.62):
    e.at("rays")
    for k in range(count):
        a = math.radians(k * 360.0 / count)
        ca, sa = math.cos(a), math.sin(a)
        rr = r1 if k % 2 == 0 else (r0 + r1) / 2
        hw = 0.03
        extruded(e, "glow" if k % 2 == 0 else "trim", Matrix.Translation((0, 0.02, 0.07)),
                 [(r0 * ca - hw * sa, r0 * sa + hw * ca), (rr * ca, rr * sa), (r0 * ca + hw * sa, r0 * sa - hw * ca)], 0.02)


def halo(e):
    e.at("halo")
    mring(e, "glow", frame((0, 0.02, 0.09), FRONT), 0.5, 0.018, 48, 6)
    mring(e, "trim", frame((0, 0.02, 0.1), FRONT), 0.54, 0.012, 48, 6)


def orbit(e):
    e.at("orbit")
    m = frame((0, 0.0, 0.0), (0.0, 1.0, 0.35))
    mring(e, "trim", m, 0.46, 0.012, 48, 6)
    ball(e, "glow", at(m, 0.46, 0.0, 0.0), 0.03, 10)


def antenna(e, tip_role="glow"):
    e.at("antenna")
    rod(e, "dark", (0, 0.36, 0.0), (0, 0.52, 0.0), 0.014, 8)
    ball(e, tip_role, (0, 0.54, 0.0), 0.03, 10)


def pendant(e):
    e.at("pendant")
    extruded(e, "trim", Matrix.Translation((0, -0.47, -0.01)), [(-0.06, 0.05), (0.06, 0.05), (0.0, -0.08)], 0.04)
    ball(e, "glow", (0, -0.47, -0.04), 0.02, 8)


def sun_back(e):
    """O sol do Raio Solar atrás do brasão: o disco de marfim com o aro de ouro e dezasseis raios,
    compridos de luz e curtos de ouro, alternados."""
    e.at("sun")
    m = frame((0, 0.02, 0.09), (0, 0, 1), front=(0, 1, 0))
    lathe(e, "metal", m, [(0.0, -0.012), (0.5, -0.012), (0.5, 0.012), (0.0, 0.012)], 48)
    mring(e, "trim", frame((0, 0.02, 0.07), FRONT), 0.5, 0.02, 56, 6)
    for k in range(16):
        a = math.radians(k * 22.5 + 11.25)
        ca, sa = math.cos(a), math.sin(a)
        r0, r1, hw = 0.52, (0.8 if k % 2 == 0 else 0.66), 0.045 if k % 2 == 0 else 0.035
        extruded(e, "glow" if k % 2 == 0 else "trim", Matrix.Translation((0, 0.02, 0.08)),
                 [(r0 * ca - hw * sa, r0 * sa + hw * ca), (r1 * ca, r1 * sa), (r0 * ca + hw * sa, r0 * sa - hw * ca)], 0.02)


def sun_wings(e, count=5, span=0.62):
    """As asas de penas de ouro do HÉLIO, em leque de cada lado."""
    for side in (-1, 1):
        e.at(f"wing_{'l' if side < 0 else 'r'}")
        right = Matrix.Translation((0.34, 0.1, 0.04)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
        m = right if side > 0 else MIRX @ right
        for k in range(count):
            ang = 108 - k * (96.0 / max(1, count - 1))
            feather(e, "trim", m, (0.0, 0.0), ang, span * (1.0 - 0.07 * k), 0.09, thickness=0.024)


def sun_badge(e):
    """O sol da equipa Raio Solar no cimo do brasão."""
    e.at("badge")
    raio_solar(e, frame((0, 0.24, -0.08), (0, 1, 0), front=(0, 0, 1)), 0.1, core=True, badge=True)


# Cada escalão junta as peças do anterior e mais alguma: sucata, engrenagem, lâminas, asas, coroa,
# gema, cristais, órbita, raios e auréola.
BUILD = {
    "ferro": dict(shape="scrap"),
    "bronze": dict(shape="heater", gear=(0.38, 14)),
    "prata": dict(shape="chevron", gear=(0.4, 16), blades=0.26),
    "ouro": dict(shape="chevron", gear=(0.42, 18), wings=(3, 0.42), crown=1),
    "platina": dict(shape="hex", gear=(0.44, 18), wings=(4, 0.48), crown=1, antenna=True, pendant=True),
    "esmeralda": dict(shape="hex", gear=(0.44, 20), wings=(4, 0.5), crown=3, gem=0.16, pendant=True),
    "diamante": dict(shape="diamond", gear=(0.46, 20), wings=(4, 0.54), crystals=7, gem=0.14, pendant=True),
    "mestre": dict(shape="hex", gear=(0.46, 22), wings=(5, 0.58), crown=3, gem=0.14, orbit=True, pendant=True),
    "grao_mestre": dict(shape="blade", gear=(0.48, 22), wings=(5, 0.62), sharp=True, crown=5, gem=0.14, pendant=True),
    "desafiante": dict(shape="hex", gear=(0.48, 24), wings=(6, 0.66), crown=5, gem=0.15, rays=12, pendant=True),
    "soberano": dict(shape="sun", sun=True, crown=5, halo=True, pendant=True),
}


def build(tier):
    spec = BUILD[tier["id"]]
    e = Emblem(tier["id"])
    if spec.get("sun"):
        sun_back(e)
        sun_wings(e)
    if spec.get("rays"):
        rays(e, spec["rays"])
    if spec.get("halo"):
        halo(e)
    if spec.get("gear"):
        back_gear(e, *spec["gear"])
    if spec.get("wings"):
        wings(e, *spec["wings"], sharp=spec.get("sharp", False))
    chassis(e, spec["shape"])
    if spec.get("blades"):
        side_blades(e, spec["blades"])
    visor(e)
    if spec.get("gem"):
        gem_core(e, spec["gem"])
    if spec.get("sun"):
        sun_badge(e)
    if spec["shape"] == "scrap":
        scrap_bits(e)
    if spec.get("crown"):
        crown(e, spec["crown"])
    if spec.get("crystals"):
        crystals(e, spec["crystals"])
    if spec.get("orbit"):
        orbit(e)
    if spec.get("antenna"):
        antenna(e)
    if spec.get("pendant"):
        pendant(e)
    return e


def realize(e, tier, mats, offset):
    """Os objetos do emblema: o nó do escalão, um nó por peça e uma malha por peça e papel."""
    root = bpy.data.objects.new(f"Emblem_{tier['id']}", None)
    bpy.context.collection.objects.link(root)
    root.location = offset
    nodes = {}
    for (piece, role), mesh in e.meshes.items():
        if piece not in nodes:
            node = bpy.data.objects.new(f"{tier['id']}__{piece}", None)
            bpy.context.collection.objects.link(node)
            node.parent = root
            nodes[piece] = node
        mesh.materials.append(mats[role])
        for poly in mesh.polygons:
            poly.use_smooth = False
        obj = bpy.data.objects.new(f"{tier['id']}__{piece}__{role}", mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = nodes[piece]
    return root


def studio():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 384
    scene.render.resolution_y = 384
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.37, 0.42, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.22
    scene.world = world
    for loc, power, size in (((-2.0, 2.5, -3.0), 380, 2.5), ((2.5, 1.0, -2.0), 200, 2.0), ((0.0, 2.0, 3.0), 300, 2.0)):
        light = bpy.data.objects.new("Light", bpy.data.lights.new("Light", "AREA"))
        light.data.energy = power
        light.data.size = size
        light.location = CONVERT @ Vector(loc)
        light.rotation_euler = (Vector((0, 0, 0)) - light.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(light)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    bpy.context.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.3
    scene.camera = cam
    return cam


def main():
    args = sys.argv[1:]
    only = args[args.index("--only") + 1] if "--only" in args else ""
    png = "--png" in args
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(parents=True, exist_ok=True)
    roots = []
    for i, tier in enumerate(TIERS):
        if only and tier["id"] != only:
            continue
        e = build(tier)
        roots.append((tier, realize(e, tier, materials(tier), (0, 0, 0))))
    if not only:
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.export_scene.gltf(filepath=str(OUT / "emblems.glb"), export_yup=True, export_materials="EXPORT",
                                  export_apply=True, use_selection=False)
        print("GLB", OUT / "emblems.glb")
    if png:
        cam = studio()
        cam.location = CONVERT @ Vector((0.25, 0.12, -6.0))
        cam.rotation_euler = (CONVERT @ Vector((0, 0.03, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        for tier, root in roots:
            for other_tier, other in roots:
                hide = other is not root
                for obj in [other] + list(other.children_recursive):
                    obj.hide_render = hide
            idx = [t["id"] for t in TIERS].index(tier["id"])
            cam.data.ortho_scale = 1.15 + 0.11 * idx          # os escalões de cima são maiores
            bpy.context.scene.render.filepath = str(OUT / f"emblem_{tier['id']}.png")
            bpy.ops.render.render(write_still=True)
            print("PNG", tier["id"])


if __name__ == "__main__":
    main()
