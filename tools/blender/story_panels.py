"""Estudos de pose, fora das vinhetas publicadas. Executar com o Python do Blender, como story_portraits.py."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import story_portraits as sp
from story_portraits import bpy, Matrix

OUT = sp.ROOT / ".godot/story_pose_studies"
# Fundo, protagonista, interlocutor, corrupção.
PAGES = {
    "n0": ("rua", 0, 109, False),
    "n6": ("arena_6", 0, 6, False),
    "n8": ("arena_8", 0, 8, False),
    "n9": ("arena_9", 0, 9, False),
    "n10": ("arena_10", 0, 10, False),
    "n5": ("arena_5", 22, 5, False),
    "n12": ("estadio", 22, 8, False),
    "h0": ("cidade", 22, 11, True),
    "h6": ("arena_s2_6", 22, 6, True),
    "h9": ("arena_s2_9", 23, 9, True),
    "h8": ("arena_s2_8", 22, 8, True),
    "h5": ("arena_s2_5", 22, 5, True),
    "h10": ("arena_s2_10", 22, 10, True),
    "h12": ("estadio", 22, 21, False),
    "e1": ("ferro_velho", 24, 25, False),
    "e2": ("ferro_velho", 26, 27, False),
    "e3": ("ferro_velho", 28, 29, False),
    "g1": ("arena_9", 0, 30, False),
    "g2": ("arena_9", 0, 31, False),
    "g3": ("arena_9", 0, 32, False),
}


def backdrop():
    bpy.ops.mesh.primitive_plane_add(size=18, location=(0, -3, 1.5),
                                     rotation=(math.pi / 2, 0, math.pi))
    mat = bpy.data.materials.new("Cenário")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    glow = nodes.new("ShaderNodeEmission")
    glow.inputs[1].default_value = 0.8
    mat.node_tree.links.new(texture.outputs[0], glow.inputs[0])
    mat.node_tree.links.new(glow.outputs[0], nodes.get("Material Output").inputs[0])
    bpy.context.object.data.materials.append(mat)
    return texture


def main():
    OUT.mkdir(exist_ok=True)
    sp.W, sp.H = 768, 460
    sp.rk.LOW_DETAIL = []
    objects = sp.rk.build_kit()
    objects.update(sp.import_redesigns())
    for obj in objects.values():
        obj.hide_render = True
        for child in obj.children:
            child.hide_render = True
    cam = sp.studio(5)
    scene = bpy.context.scene
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 93
    bg = backdrop()
    for i, (page, (place, left, right, corrupt)) in enumerate(PAGES.items()):
        if "--" in sys.argv and page not in sys.argv[sys.argv.index("--") + 1:]:
            continue
        bg.image = bpy.data.images.load(str(sp.ROOT / "art/story/scenes" / (place + ".png")), check_existing=True)
        cast = []
        for skin in (left, right):
            entry = sp.recipe(skin, "3b6fe0" if skin == 109 else sp.TEAM)
            dark = corrupt and skin == right
            mood = "angry" if dark or skin in (5, 25, 29) else "happy"
            mats = sp.materials(entry["palette"], mood, dark)
            pieces, shape = sp.assemble(objects, entry, mats)
            cast.append((pieces, float(shape["center"]) * entry["scale"][1],
                         [o.matrix_world.copy() for o in pieces]))
        # Plano de conjunto e contracampo aproximado. Fixar os pés ao rodar o corpo.
        for shot in (1, 2):
            side = (-1 if i % 2 else 1) * (1 if shot == 1 else -1)
            for sign, (pieces, height, poses) in zip((1, -1), cast):
                turn = sign * (0.53 if shot == 1 else 0.32)
                pose = Matrix.Translation((sign * 1.02, sign * side * 0.28, 0)) @ Matrix.Rotation(turn, 4, 'Z')
                for obj, original in zip(pieces, poses):
                    obj.matrix_world = pose @ original
            x = side * (0.14 if shot == 1 else 0.75)
            y = (cast[0 if side > 0 else 1][1] - (0.34 if shot == 1 else 0.1))
            cam.location = sp.godot((x - side * 0.85, y + (i % 3 - 1) * 0.46, -5.7 if shot == 1 else -3.72))
            cam.rotation_euler = (sp.godot((x, y, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
            cam.rotation_euler.rotate_axis("Z", side * 0.09)
            scene.render.filepath = str(OUT / f"{page}_{shot}.jpg")
            bpy.ops.render.render(write_still=True)
        for pieces, _, _ in cast:
            for obj in pieces:
                bpy.data.objects.remove(obj, do_unlink=True)


if __name__ == "__main__":
    main()
