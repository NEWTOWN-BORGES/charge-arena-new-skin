#!/usr/bin/env python3
"""Corta os robôs do cartão da ultimate (scripts/ui/ultimate_card.gd): da cintura para cima, a cabeça sempre no mesmo sítio, com
contorno de tinta e a margem branca de um recorte de papel.

    ROBOS_NOVOS=bit_novo,salvo_novo,… LADO=2048 godot -s tools/render_ultimates.gd        (os 24, em .qa/ult/)
    python3 tools/art/ult_cast.py [peles]

Escreve art/ui/cards/ult/cast_<pele>.webp, 1200x1140, e diz onde se junta o poder em cada um (SPOTS do cartão).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/ui/cards/ult"
SIZE = (1200, 1140)
AXIS = (640, 1060)      # onde fica a cintura
TORSO = 470             # do meio da cabeça à cintura
INK, PAPER = 3.5, 12.0  # o contorno e a margem
# Os esguios um pouco maiores; mais pequenos os que não cabem de arma ao alto.
GROW = {0: 1.12, 22: 1.08, 8: 1.16, 19: 1.16, 7: 0.74, 18: 0.74, 10: 0.94, 21: 0.94, 16: 0.70, 11: 0.94, 23: 0.94}


def cut(skin: int) -> tuple:
    robot = Image.open(ROOT / f".qa/ult/cast_{skin}.png").convert("RGBA")
    side = robot.width
    sx, sy, bx, by, wx, wy = (float(v) * side for v in (ROOT / f".qa/ult/spot_{skin}.txt").read_text().split())
    scale = TORSO * GROW.get(skin, 1.0) / max(wy - by, 1.0)
    x0, y0 = (bx + wx) * 0.5 - AXIS[0] / scale, wy - AXIS[1] / scale
    box = (x0, y0, x0 + SIZE[0] / scale, y0 + SIZE[1] / scale)
    # (Com a cor multiplicada pela transparência, para a borda não puxar o preto do fundo.)
    rgba = np.asarray(robot, np.float32) / 255.0
    flat = np.dstack([rgba[..., :3] * rgba[..., 3:], rgba[..., 3:]])
    bands = [Image.fromarray(flat[..., i]).transform(SIZE, Image.EXTENT, box, Image.BICUBIC) for i in range(4)]
    flat = np.clip(np.dstack([np.asarray(b) for b in bands]), 0, 1)
    alpha = flat[..., 3]
    color = flat[..., :3] / np.maximum(alpha[..., None], 1e-3)
    look = Image.fromarray((np.clip(color, 0, 1) * 255).astype(np.uint8))
    look = ImageEnhance.Contrast(ImageEnhance.Color(look).enhance(1.12)).enhance(1.10)
    color = np.asarray(look, np.float32) / 255.0
    away = ndimage.distance_transform_edt(alpha < 0.5)
    ink = np.clip(INK + 0.5 - away, 0, 1)
    paper = np.clip(INK + PAPER + 0.5 - away, 0, 1)
    out = np.ones_like(color)                                               # o papel
    out = out * (1 - ink[..., None]) + np.array([0.05, 0.06, 0.09]) * ink[..., None]
    out = out * (1 - alpha[..., None]) + color * alpha[..., None]
    done = np.dstack([out, np.maximum(paper, alpha)])
    done[done[..., 3] <= 0.002] = 0
    Image.fromarray((np.clip(done, 0, 1) * 255).astype(np.uint8), "RGBA").save(OUT / f"cast_{skin}.webp", quality=88, method=5)
    return round((sx - x0) * scale / SIZE[0], 3), round((sy - y0) * scale / SIZE[1], 3)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for skin in [int(v) for v in sys.argv[1].split(",")] if len(sys.argv) > 1 else range(24):
        print("\t%d: Vector2(%s, %s)," % (skin, *cut(skin)))


if __name__ == "__main__":
    main()
