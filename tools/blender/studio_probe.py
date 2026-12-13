"""O estúdio do design_sheet tal como o metal o vê.

    python3 tools/blender/studio_probe.py

Renderiza uma esfera cromada (metálico 1, rugosidade 0,32: a do metal dos robôs) no estúdio das
folhas de design (design_sheet.studio), pela câmara 3/4 das folhas, e lê-a em luz linear. Cada
píxel da esfera é o estúdio refletido numa direção, já desfocado pela rugosidade. Daí saem os
números do studio_env dos shaders dos robôs (shaders/robot_paint.gdshader e
robot_paint_low.gdshader): o céu e o chão longe das luzes, e o pico e a largura de cada luz.
"""
import math
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import design_sheet as ds  # noqa: E402

VIEW = Vector((0.55, 0.32, -0.8)).normalized()   # a câmara 3/4 das folhas (Godot)
LAMPS = {"KEY": (-3.5, 5.5, -4.5), "FILL": (4.5, 3.0, -2.0), "RIM": (0.5, 3.5, 5.0)}
WIDTH, HEIGHT, SCALE, RADIUS = 600, 600, 1.2, 0.42


def camera_basis():
    """Os eixos da câmara no espaço do Godot: direita, cima e para a câmara."""
    z = VIEW
    x = Vector((0, 1, 0)).cross(z).normalized()
    return x, z.cross(x), z


def view_space(v):
    x, y, z = camera_basis()
    v = Vector(v).normalized()
    return np.array([v.dot(x), v.dot(y), v.dot(z)])


def render(path):
    ds.rk.reset()
    cam = ds.studio(WIDTH, HEIGHT, 128)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=128, ring_count=64, radius=RADIUS, location=ds.godot((0, 1.0, 0)))
    sphere = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    chrome = bpy.data.materials.new("chrome")
    chrome.use_nodes = True
    bsdf = chrome.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (1, 1, 1, 1)
    bsdf.inputs["Metallic"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 0.32
    sphere.data.materials.append(chrome)
    scene = bpy.context.scene
    scene.render.image_settings.file_format = "OPEN_EXR"
    ds.shoot(cam, tuple(VIEW), (0, 1.0, 0), SCALE, path)


def main():
    path = Path(tempfile.mkdtemp(prefix="studio_probe_")) / "chrome.exr"
    render(path)
    img = bpy.data.images.load(str(path))
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1, :, :3]
    rad = RADIUS / SCALE * w
    up = view_space((0, 1, 0))
    lamps = {k: view_space(Vector(v) - Vector((0, 1, 0))) for k, v in LAMPS.items()}
    samples = []
    for y in range(h):
        for x in range(w):
            nx, ny = (x + 0.5 - w / 2) / rad, (h / 2 - y - 0.5) / rad
            r2 = nx * nx + ny * ny
            if r2 > 0.95:
                continue
            nz = math.sqrt(1 - r2)
            reflected = np.array([2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1])
            samples.append((reflected, px[y, x]))
    def angle(r, lamp):
        return math.degrees(math.acos(max(-1.0, min(1.0, float(r @ lamp)))))
    far = [(r, c) for r, c in samples if min(angle(r, l) for l in lamps.values()) > 40]
    sky = np.array([c for r, c in far if r @ up > 0.35]).mean(0)
    floor = np.array([c for r, c in far if r @ up < -0.5]).mean(0)
    print("STUDIO_UP     %s" % np.round(up, 3))
    print("STUDIO_SKY    %s" % np.round(sky, 3))
    print("STUDIO_FLOOR  %s" % np.round(floor, 3))
    # Da horizontal para baixo: onde o chão aparece (a passagem do céu para o chão).
    for lo in (0.3, 0.15, 0.0, -0.1, -0.2, -0.3, -0.45):
        band = [c for r, c in far if lo <= r @ up < lo + 0.15]
        if band:
            print("  altura %+.2f..%+.2f  %s" % (lo, lo + 0.15, np.round(np.mean(band, axis=0), 3)))
    background = float(sky.mean())
    for name, lamp in lamps.items():
        ring = {}
        for r, c in samples:
            a = angle(r, lamp)
            if a < 30:
                ring.setdefault(int(a // 3) * 3, []).append(float(c.mean()) - background)
        prof = {a: np.mean(v) for a, v in sorted(ring.items())}
        peak = prof[0]
        # A largura: a gaussiana que passa pelos pontos entre 10% e 90% do pico.
        fits = [math.radians(a + 1.5) / math.sqrt(-math.log(v / peak)) for a, v in prof.items() if 0.1 < v / peak < 0.9]
        print("STUDIO_%-5s  direção %s  pico %.2f  largura %.3f rad" % (name, np.round(lamp, 3), peak, float(np.median(fits))))


main()
