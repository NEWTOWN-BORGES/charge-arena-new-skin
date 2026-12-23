"""A luz do campo leve: para cada arena, o ganho e o brilho (por cor) que fazem a pintura de court_leve.gdshader igual ao campo
iluminado a sério (imagens de cozer_campo.gd medir). Escreve tools/a15/campo/campo.json. Uso: acertar_campo.py <pasta>"""
import glob, json, os, sys
import numpy as np
from PIL import Image
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "campo")
out = json.load(open(os.path.join(here, "campo.json")))
for path in sorted(glob.glob(sys.argv[1] + "/*_leve.png")):
    name = os.path.basename(path)[:-9]
    light = np.asarray(Image.open(path).convert("RGB"), float) / 255
    real = np.asarray(Image.open(path.replace("_leve", "_certo")).convert("RGB"), float) / 255
    floor = ~((light[..., 0] > .97) & (light[..., 1] < .03)) & ~((real[..., 0] > .97) & (real[..., 1] < .03))
    rows = np.broadcast_to(np.arange(light.shape[0])[:, None] / light.shape[0], floor.shape)[floor]
    k, c, left, lean = [], [], [], []
    for ch in range(3):
        # Quase em luz linear (o quadrado): é aí que as luzes se somam, e a conta no telemóvel é uma raiz. O reflexo do céu no
        # chão cresce para o fundo da arena: vai com a altura no ecrã.
        x, y = light[..., ch][floor] ** 2, real[..., ch][floor] ** 2
        terms = np.stack([x, np.ones_like(x), rows, rows * rows], 1)
        keep = np.ones(len(x), bool)
        for _ in range(3):          # sem os riscos e o emblema, que brilham à sua maneira
            found = np.linalg.lstsq(terms[keep], y[keep], rcond=None)[0]
            off = np.sqrt(np.maximum(terms @ found, 0)) - np.sqrt(y)
            keep = np.abs(off) < np.percentile(np.abs(off), 92)
        for _ in range(12):         # e em média a mesma cor, medida como se vê
            found[1] -= off.mean() * 2.0 * np.sqrt(y).mean() * 0.7
            off = np.sqrt(np.maximum(terms @ found, 0)) - np.sqrt(y)
        k.append(round(float(found[0]), 4)); c.append([round(float(v), 5) for v in found[1:]])
        left.append(float(np.abs(off).mean() * 255)); lean.append(float(off.mean() * 255))
    out[name] = {"k": k, "c": [[c[ch][i] for ch in range(3)] for i in range(3)]}
    print(name, k, "erro médio", ["%.1f" % e for e in left], "desvio", ["%.1f" % e for e in lean])
json.dump(out, open(os.path.join(here, "campo.json"), "w"), indent=1, sort_keys=True)
