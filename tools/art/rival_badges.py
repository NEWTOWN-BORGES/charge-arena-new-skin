#!/usr/bin/env python3
"""As caras dos rivais nas marcas da História no mapa, tiradas dos lutadores do cartão VS (art/ui/cards/vs, de
tools/render_vs.gd e tools/art/vs_fighters.py).

    python3 tools/art/rival_badges.py

Escreve art/ui/icones/rivais.png: a cara de cada um dos 24 robôs em quadrados de 192, seis por linha, pela ordem de
Skins.CATALOG, com a cor dele (UiKit.ROBOT_SUNS) por trás.
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
CELL = 192
FINE = 3                              # desenha-se a três vezes o tamanho
# robô: centro e lado da cara na imagem de 1500x1000
FACES = [(835, 205, 400), (755, 235, 480), (800, 205, 450), (815, 345, 660), (740, 215, 470), (785, 285, 500),
         (735, 215, 460), (765, 265, 440), (835, 195, 400), (800, 260, 540), (825, 285, 460), (720, 325, 500),
         (725, 265, 480), (795, 455, 480), (785, 470, 640), (775, 325, 590), (810, 290, 500), (775, 385, 500),
         (725, 245, 460), (810, 235, 420), (735, 285, 640), (775, 365, 500), (740, 300, 420), (675, 310, 500)]


def suns() -> list[tuple[int, int, int]]:
    text = (ROOT / "scripts/ui/ui_kit.gd").read_text(encoding="utf-8")
    block = re.search(r"const ROBOT_SUNS := \[(.*?)\]", text, re.S).group(1)
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in re.findall(r'"([0-9a-f]{6})"', block)]


def ground(tone: tuple[int, int, int], size: int) -> Image.Image:
    """A cor do robô: escura em cima, acesa em baixo, com uma faixa inclinada como as placas do jogo."""
    y, x = np.mgrid[0:size, 0:size] / size
    colour = np.array(tone, float)
    light = 0.20 + 0.62 * y ** 1.2
    band = ((x + 0.45 * y) % 0.72 < 0.34) * 0.13
    out = colour * (light + band)[..., None] + np.array([12, 14, 20]) * (1 - light)[..., None]
    return Image.fromarray(np.clip(out, 0, 255).astype("uint8"), "RGB")


def face(robot: int, tone: tuple[int, int, int]) -> Image.Image:
    size = CELL * FINE
    x, y, side = FACES[robot]
    art = Image.open(ROOT / f"art/ui/cards/vs/cast_{robot}.png").convert("RGBA")
    cut = Image.new("RGBA", (side, side))
    cut.paste(art, (side // 2 - x, side // 2 - y))
    cut = cut.resize((size, size), Image.LANCZOS)
    out = ground(tone, size).convert("RGBA")
    # Um halo da cor dele, para a cabeça se separar do fundo.
    halo = Image.new("RGBA", (size, size), (*[min(255, int(c * 0.6 + 110)) for c in tone], 0))
    halo.putalpha(cut.getchannel("A").filter(ImageFilter.GaussianBlur(size * 0.045)).point(lambda v: int(v * 0.55)))
    out.alpha_composite(halo)
    out.alpha_composite(cut)
    return out.convert("RGB").resize((CELL, CELL), Image.LANCZOS)


def main() -> None:
    out = Image.new("RGB", (CELL * 6, CELL * 4))
    for robot, tone in enumerate(suns()):
        out.paste(face(robot, tone), (robot % 6 * CELL, robot // 6 * CELL))
    out.save(ROOT / "art/ui/icones/rivais.png", optimize=True)


if __name__ == "__main__":
    main()
