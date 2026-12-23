#!/usr/bin/env python3
"""As folhas aprovadas da BD, onde as houver (a lista está em comic_preview.gd): a pasta docs não entra no jogo, por isso vão em
bruto para art/ na pasta de trabalho da exportação, como nos APKs.

Uso: tools/pc/folhas_bd.py <pasta de trabalho>
"""
import pathlib
import re
import shutil
import sys

work = pathlib.Path(sys.argv[1])
preview = work / "scripts/story/comic_preview.gd"
if preview.exists():
    out = work / "art/story/comic/paginas"
    out.mkdir(parents=True, exist_ok=True)
    for chapter, pages in re.findall(r'"id": "([\w-]+)"[^{}]*?"pages": (\d+)', preview.read_text(encoding="utf-8")):
        for n in range(1, int(pages) + 1):
            name = f"{chapter}-P{n:02d}"
            shutil.copy(work / f"docs/bd/paginas/{chapter}/{name}.webp", out / f"{name}.page")
    print("BD:", len(list(out.iterdir())), "folhas")
