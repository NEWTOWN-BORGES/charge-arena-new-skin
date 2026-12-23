#!/usr/bin/env python3
"""Corta os lutadores do cartão VS (scripts/ui/versus_card.gd) à medida: da cintura para cima, sempre com o corpo no mesmo sítio.

    ROBOS_NOVOS=bit_novo,salvo_novo,… LADO=2048 godot -s tools/render_vs.gd        (os 24, em .qa/vs/)
    python3 tools/art/vs_fighters.py

Escreve art/ui/cards/vs/cast_<pele>.png, 1500x1000.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/ui/cards/vs"
SIZE = (1500, 1000)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for skin in range(24):
        robot = Image.open(ROOT / f".qa/vs/cast_{skin}.png").convert("RGBA")
        unit = robot.width / 2048.0
        top = robot.getchannel("A").getbbox()[1]
        # (Os que têm uma antena, asas ou um chapéu muito altos ficam um pouco mais abaixo; os outros, à mesma altura.)
        y0 = int(min(top - 20 * unit, 330 * unit))
        box = (int(200 * unit), y0, int(1700 * unit), y0 + int(1000 * unit))
        robot.crop(box).resize(SIZE, Image.LANCZOS).save(OUT / f"cast_{skin}.png", optimize=True)
        print(skin, box)


if __name__ == "__main__":
    main()
