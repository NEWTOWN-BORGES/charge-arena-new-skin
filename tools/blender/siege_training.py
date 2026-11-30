"""Sala de TREINO do Castle Siege (APK de teste do BIT): um hangar pequeno, fechado, para 1 contra 1.

    python3 tools/blender/siege_training.py [pasta_para_render]

Escala real (1 unidade = 1 m), Z para cima no Blender (o glTF passa a Y). O hangar tem 88 x 32 m:
os dois castelos ocupam as pontas (a 31 m do meio) e o meio é a zona de treino — caixotes,
pilares, muros baixos, uma plataforma com rampa e alvos —, com paredes de painéis, faixas de
aviso, luzes no teto e portões nas pontas. Cada peça sólida leva uma caixa "-colonly" (o Godot faz
dela um corpo estático). Escreve art/worlds/siege_treino.glb.
"""
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "art" / "worlds" / "siege_treino.glb"
HX, HY, H = 44.0, 16.0, 9.0       # meia largura, meia profundidade, altura das paredes

COLORS = {
    "floor": (0.17, 0.19, 0.23), "floor_line": (0.95, 0.72, 0.15), "wall": (0.33, 0.36, 0.42),
    "panel": (0.24, 0.27, 0.32), "hazard": (0.95, 0.72, 0.12), "dark": (0.08, 0.09, 0.11),
    "crate": (0.55, 0.38, 0.2), "crate_band": (0.2, 0.22, 0.26), "metal": (0.62, 0.66, 0.72),
    "glow": (0.55, 0.9, 1.0), "glow_warm": (1.0, 0.75, 0.4), "target": (0.9, 0.2, 0.2), "white": (0.92, 0.92, 0.9),
}
EMISSIVE = {"glow": 4.0, "glow_warm": 3.0}


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*COLORS[name], 1)
    b.inputs["Roughness"].default_value = 0.55
    if name == "metal":
        b.inputs["Metallic"].default_value = 0.8
    if name in EMISSIVE:
        b.inputs["Emission Color"].default_value = (*COLORS[name], 1)
        b.inputs["Emission Strength"].default_value = EMISSIVE[name]
    return m


def box(name, center, size, mat, solid=True, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material(mat))
    ob = bpy.data.objects.new(name, me)
    ob.location = center
    bpy.context.collection.objects.link(ob)
    if solid:
        col = bpy.data.objects.new(name + "-colonly", bpy.data.meshes.new(name + "_c"))
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        bm.to_mesh(col.data)
        bm.free()
        col.location = center
        bpy.context.collection.objects.link(col)
    return ob


def cyl(name, center, r, h, mat, solid=True, seg=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material(mat))
    ob = bpy.data.objects.new(name, me)
    ob.location = center
    bpy.context.collection.objects.link(ob)
    if solid:
        box(name + "_b", center, (r * 1.6, r * 1.6, h), mat, solid=True).hide_render = True
        bpy.data.objects.remove(bpy.data.objects[name + "_b"])
        col = bpy.data.objects[name + "_b-colonly"]
        col.name = name + "-colonly"
    return ob


def ramp(name, x0, x1, y, width, z0, z1, mat):
    """Rampa de x0 (altura z0) a x1 (altura z1)."""
    bm = bmesh.new()
    hw = width / 2
    vs = [bm.verts.new(p) for p in ((x0, y - hw, 0), (x1, y - hw, 0), (x1, y + hw, 0), (x0, y + hw, 0),
                                    (x0, y - hw, z0), (x1, y - hw, z1), (x1, y + hw, z1), (x0, y + hw, z0))]
    for f in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    me.materials.append(material(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    col = bpy.data.objects.new(name + "-colonly", me.copy())
    bpy.context.collection.objects.link(col)
    bm.free()


def hangar():
    box("chao", (0, 0, -0.25), (HX * 2, HY * 2, 0.5), "floor")
    # Linhas no chão: o meio e as zonas.
    box("linha_meio", (0, 0, 0.005), (0.25, HY * 2 - 1, 0.01), "floor_line", solid=False)
    for x in (-20, 20):
        box("linha_%d" % x, (x, 0, 0.005), (0.15, HY * 2 - 1, 0.01), "floor_line", solid=False)
    for x in range(-40, 41, 8):
        box("grelha_%d" % x, (x, 0, 0.004), (0.05, HY * 2 - 1, 0.008), "panel", solid=False)
    # Paredes: painéis com reforços, faixa de aviso em baixo e luzes em cima.
    for sy in (-1, 1):
        box("parede_%d" % sy, (0, sy * (HY + 0.5), H / 2), (HX * 2 + 2, 1.0, H), "wall")
        box("aviso_%d" % sy, (0, sy * (HY - 0.02), 0.5), (HX * 2, 0.06, 0.5), "hazard", solid=False)
        for x in range(-42, 43, 6):
            box("reforco_%d_%d" % (sy, x), (x, sy * (HY - 0.1), H / 2), (0.5, 0.25, H), "panel", solid=False)
            box("luz_parede_%d_%d" % (sy, x), (x + 3, sy * (HY - 0.05), 6.5), (1.8, 0.08, 0.18), "glow", solid=False)
    for sx in (-1, 1):
        box("fundo_%d" % sx, (sx * (HX + 0.5), 0, H / 2), (1.0, HY * 2 + 2, H), "wall")
        box("portao_%d" % sx, (sx * (HX - 0.05), 0, 3.5), (0.1, 10, 7), "panel", solid=False)
        for z in (1.2, 2.6, 4.0, 5.4):
            box("portao_risca_%d_%.1f" % (sx, z), (sx * (HX - 0.12), 0, z), (0.06, 9.6, 0.12), "hazard", solid=False)
    # Teto: vigas e luzes (sem colisão: está alto).
    for x in range(-40, 41, 10):
        box("viga_%d" % x, (x, 0, H + 0.3), (0.6, HY * 2 + 2, 0.6), "dark", solid=False)
        box("luz_teto_%d" % x, (x + 5, 0, H - 0.1), (0.5, HY * 1.4, 0.12), "glow_warm", solid=False)
    box("teto", (0, 0, H + 0.7), (HX * 2 + 2, HY * 2 + 2, 0.2), "dark", solid=False)


def training_zone():
    """O meio do hangar (|x| < 20): cobertura para o 1 contra 1, espelhada em X."""
    for sx in (-1, 1):
        # Caixotes empilhados (cobertura alta e baixa).
        for i, (x, y, z) in enumerate(((8, -9, 0.75), (8, -7.4, 0.75), (8, -8.2, 2.25), (14, 6, 0.75))):
            box("caixote_%d_%d" % (sx, i), (sx * x, y, z), (1.5, 1.5, 1.5), "crate", bevel=0.05)
            box("caixote_banda_%d_%d" % (sx, i), (sx * x, y, z), (1.54, 1.54, 0.2), "crate_band", solid=False)
        # Muros baixos (agachar atrás).
        box("muro_%d" % sx, (sx * 12, -1.5, 0.6), (0.6, 5.0, 1.2), "wall", bevel=0.05)
        box("muro_topo_%d" % sx, (sx * 12, -1.5, 1.22), (0.66, 5.06, 0.06), "hazard", solid=False)
        # Pilares (cobertura total).
        for y in (-4.5, 5.0):
            box("pilar_%d_%.0f" % (sx, y), (sx * 5, y, H / 2), (1.2, 1.2, H), "panel")
            box("pilar_faixa_%d_%.0f" % (sx, y), (sx * 5, y, 1.0), (1.26, 1.26, 0.4), "hazard", solid=False)
        # Alvo de treino num poste.
        cyl("alvo_poste_%d" % sx, (sx * 17, 10, 1.0), 0.08, 2.0, "metal", solid=False)
        cyl("alvo_%d" % sx, (sx * 17, 10, 2.2), 0.6, 0.12, "target", solid=False)
    # Plataforma ao meio, com rampas dos dois lados (ver de cima, saltar para baixo).
    box("plataforma", (0, 8.5, 1.0), (6, 5, 2.0), "panel")
    box("plataforma_borda", (0, 8.5, 2.03), (6.06, 5.06, 0.06), "hazard", solid=False)
    ramp("rampa_e", -9, -3, 8.5, 3.0, 0.0, 2.0, "panel")
    ramp("rampa_d", 9, 3, 8.5, 3.0, 0.0, 2.0, "panel")
    box("bloco_meio", (0, -6, 0.9), (2.4, 2.4, 1.8), "crate", bevel=0.05)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    hangar()
    training_zone()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_yup=True,
                              export_apply=True, export_materials="EXPORT")
    print("TREINO", OUTPUT, OUTPUT.stat().st_size, "bytes")
    if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py"):
        render(Path(sys.argv[-1]))


def render(folder):
    folder.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    for o in bpy.data.objects:
        if o.name.endswith("-colonly"):
            o.hide_render = True
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1000, 560
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.3
    sc.world = w
    sun = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "AREA"))
    sun.data.energy = 6000
    sun.data.size = 30
    sun.location = (0, 0, H - 0.5)
    bpy.context.collection.objects.link(sun)
    for o in bpy.data.objects:
        if o.name.startswith("teto"):
            o.hide_render = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    cam.location = (-26, -30, 22)
    cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 24
    sc.camera = cam
    sc.render.filepath = str(folder / "treino.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
