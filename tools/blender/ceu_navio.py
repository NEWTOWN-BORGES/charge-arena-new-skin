"""As nuvens do céu do navio da LUTA: bancos de cúmulos a toda a volta, com o sol da tarde de um lado e o azul do céu do outro.

    python3 tools/blender/ceu_navio.py -- [amostras] [largura]     -> art/fight/navio_nuvens.png

A imagem dá a volta toda (a esquerda é o sul) e vai, em seno da altura, de -0,035 a 0,80; a cor vem limpa e a transparência no alfa.
No jogo: shaders/fight_ceu_mar.gdshader."""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cenario_kit as K                                                                # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SOL = (0.62, -0.50, 0.52)
FAIXA = (-0.035, 0.80)
TAU = math.tau
rng = random.Random(41)


def monte(bolas, nome):
    """Uma nuvem: muitas bolas fundidas, com a barriga lisa e a pele em couve-flor."""
    mb = bpy.data.metaballs.new(nome)
    mb.resolution = mb.render_resolution = 0.030
    mb.threshold = 0.25
    for p, r in bolas:
        e = mb.elements.new()
        e.co = p
        e.radius = r
    o = bpy.data.objects.new(nome, mb)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    ob = bpy.data.objects.new(nome, me)
    for poly in me.polygons:
        poly.use_smooth = True
    return ob


def cumulo(largo, alto, seed):
    """As bolas de um cúmulo: uma base larga e chata, e montes redondos uns por cima dos outros, mais altos ao meio."""
    r = random.Random(seed)
    bolas = []
    n = r.randint(6, 8)
    for i in range(n):
        x = ((i + 0.5) / n - 0.5) * largo * 0.92 + r.uniform(-0.05, 0.05) * largo
        monte = max(0.0, 1.0 - abs(x / largo * 1.9) ** 1.7)
        h = alto * (0.22 + 0.78 * monte * r.uniform(0.62, 1.0))
        raio = largo * r.uniform(0.115, 0.165) * (0.72 + 0.45 * monte)
        z = raio * 0.45
        while z < h:
            t = z / max(h, 0.01)
            for _ in range(2 if t < 0.7 else 3):                                       # os de cima, mais e mais pequenos: a couve-flor
                a = r.uniform(0, TAU)
                d = raio * r.uniform(0.15, 0.80)
                bolas.append(((x + math.cos(a) * d, math.sin(a) * d * 0.8, z), raio * r.uniform(0.70, 1.0) * (1.0 - 0.30 * t)))
            z += raio * 0.52
    for i in range(14):
        x = (i / 13 - 0.5) * largo * 1.02
        raio = 0.105 * largo * r.uniform(0.75, 1.1) * (1.0 - 0.35 * abs(2 * i / 13 - 1) ** 2)
        bolas.append(((x, r.uniform(-0.10, 0.10) * largo, raio * 0.40), raio))
    return bolas


def pele(ob, forte, tam):
    """O enrugado: ruído em bolhas por cima da malha."""
    for k, (f, t) in enumerate(((forte, tam), (forte * 0.45, tam * 0.42))):
        tex = bpy.data.textures.new("bolhas%d" % k, "VORONOI")
        tex.noise_scale = t
        tex.distance_metric = "DISTANCE_SQUARED"
        tex.noise_intensity = 1.0
        m = ob.modifiers.new("pele%d" % k, "DISPLACE")
        m.texture = tex
        m.strength = -f
        m.mid_level = 0.35


def cena():
    K.reset()
    sc = bpy.context.scene
    m = bpy.data.materials.new("nuvem")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.94, 0.93, 0.95, 1)
    b.inputs["Roughness"].default_value = 1.0
    b.inputs["Specular IOR Level"].default_value = 0.0
    b.inputs["Subsurface Weight"].default_value = 0.65                                 # a luz passa pelas bordas
    b.inputs["Subsurface Radius"].default_value = (1.0, 0.72, 0.55)
    b.inputs["Subsurface Scale"].default_value = 0.55
    moldes = []
    for i in range(7):
        ob = monte(cumulo(rng.uniform(3.0, 4.2), rng.uniform(1.0, 1.9), 100 + i), "molde%d" % i)
        ob.data.materials.append(m)
        pele(ob, 0.17, 0.34)
        moldes.append(ob)
    # (volta em graus a partir do norte, altura em graus, distância, tamanho): bancos no horizonte e poucas soltas mais acima.
    lista = []
    for i in range(26):
        az = i * 360.0 / 26 + rng.uniform(-5, 5)
        lista.append((az, rng.uniform(-1.0, 0.9), rng.uniform(150, 190), rng.uniform(9.0, 17.0)))
    for az, el, tam in ((8, 6, 17), (46, 11, 10), (84, 5, 15), (158, 7, 16), (196, 12, 11), (232, 6, 18), (276, 9, 13), (312, 5, 17), (344, 17, 8), (214, 23, 7), (66, 25, 6.5), (292, 27, 6.5), (176, 31, 5), (24, 34, 5)):
        lista.append((az + rng.uniform(-4, 4), el, 120.0, tam))
    for i, (az, el, longe, tam) in enumerate(lista):
        src = moldes[i % len(moldes)]
        ob = bpy.data.objects.new("nuvem%d" % i, src.data)
        for md in src.modifiers:
            c = ob.modifiers.new(md.name, md.type)
            c.texture, c.strength, c.mid_level = md.texture, md.strength, md.mid_level
        a = math.radians(az)
        e = math.radians(el)
        at = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))) * longe
        alto = 0.62 if el < 4 else 0.80
        ob.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(-a + (math.pi if rng.random() < 0.5 else 0.0) + rng.uniform(-0.3, 0.3), 4, "Z") @ Matrix.Diagonal((tam, tam * 0.8, tam * alto, 1))
        sc.collection.objects.link(ob)
    K.sun(SOL, "#ffc58a", 4.7, 0.06)
    K.sky("#7fa9e8", "#ffc79c", 1.05)
    return sc


def pinta(samples, w):
    sc = cena()
    cam = bpy.data.cameras.new("ceu")
    cam.type = "PANO"
    cam.panorama_type = "EQUIRECTANGULAR"
    lo, hi = math.asin(FAIXA[0]) - 0.01, math.asin(FAIXA[1]) + 0.01
    cam.latitude_min, cam.latitude_max = lo, hi
    cam.longitude_min, cam.longitude_max = -math.pi, math.pi
    o = bpy.data.objects.new("ceu", cam)
    o.rotation_euler = (math.pi / 2, 0, 0)                                              # a olhar para norte
    sc.collection.objects.link(o)
    sc.camera = o
    h = int(w * (hi - lo) / TAU)
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.use_compositing = False
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_mode = "RGBA"
    K.QA.mkdir(parents=True, exist_ok=True)
    cru = K.QA / "nuvens.exr"
    sc.render.filepath = str(cru)
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(str(cru), check_existing=False)
    im.colorspace_settings.name = "Non-Color"
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)                                                            # de baixo para cima
    # De graus para seno da altura, e a primeira coluna passa a ser o norte (no Blender é o meio).
    H = w // 4
    s = FAIXA[0] + (np.arange(H) + 0.5) / H * (FAIXA[1] - FAIXA[0])
    y = (np.arcsin(s) - lo) / (hi - lo) * h - 0.5
    y0 = np.clip(np.floor(y).astype(int), 0, h - 2)
    f = np.clip(y - y0, 0, 1)[:, None, None].astype(np.float32)
    out = px[y0] * (1 - f) + px[y0 + 1] * f
    out = np.roll(out, w // 2, axis=1)[::-1]
    a = np.clip(out[..., 3:], 0, 1)
    rgb = out[..., :3] / np.maximum(a, 1e-3)
    # As de baixo perdem-se no ar da tarde.
    s = s[::-1][:, None, None]
    a = a * np.clip((s - FAIXA[0]) / 0.045, 0, 1)
    # A cor das nuvens passa para a volta delas, para as bordas não ficarem sujas.
    peso = (a > 0.02).astype(np.float32)
    cor, soma = rgb * peso, peso
    for passo in (1, 2, 4, 8, 16, 32):
        for eixo in (0, 1):
            c2 = cor + np.roll(cor, passo, eixo) + np.roll(cor, -passo, eixo)
            soma = soma + np.roll(soma, passo, eixo) + np.roll(soma, -passo, eixo)
            cor = c2
        m = np.maximum(soma, 1e-6)
        cor, soma = cor / m * (soma > 0), (soma > 0).astype(np.float32)
    rgb = np.where(peso > 0, rgb, cor)
    rgb = np.clip(rgb / 1.6, 0, 1)
    enc = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(np.maximum(rgb, 1e-9), 1 / 2.4) - 0.055)
    from PIL import Image
    Image.fromarray((np.concatenate([enc, a], -1) * 255 + 0.5).astype(np.uint8), "RGBA").save(ROOT / "art" / "fight" / "navio_nuvens.png", optimize=True)
    K.log("GUARDADO navio_nuvens.png", w, H)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    pinta(int(args[0]) if args else 48, int(args[1]) if len(args) > 1 else 4096)
