#!/usr/bin/env python3
"""Junta as peças dos emblemas da RANQUEADA (tools/blender/rank_emblems.py) para o jogo.

    python3 tools/art/rank_atlas.py <pasta das peças>

Escreve em art/ui/ranked/: <escalão>.webp (as peças recortadas e arrumadas), emblemas.json (onde está cada uma e onde assenta no
quadro de 640x640) e escada.webp (os onze emblemas montados, 256x256 cada, 4 por fila).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/ui/ranked"
TIERS = "ferro bronze prata ouro platina esmeralda diamante mestre grao_mestre desafiante soberano".split()
LADO, LARGO, CELA = 640, 1024, 256


def acaba(im: Image.Image) -> Image.Image:
    """Mais contraste e um fio escuro à volta, para as peças se distinguirem umas das outras."""
    a = np.asarray(im.convert("RGBA"), np.float32) / 255
    c, alfa = a[..., :3], a[..., 3]
    media = c.mean(-1, keepdims=True)
    c = np.clip(media + (c - media) * 1.12, 0, 1)
    c = np.clip(c + 0.10 * np.sin((c - 0.5) * np.pi) * (1 - np.abs(2 * c - 1)), 0, 1)
    # O fio: o que está a menos de 2 px da beira escurece.
    m = Image.fromarray((alfa * 255).astype(np.uint8))
    dentro = np.asarray(ImageOps.expand(m, 3).resize((m.width + 6, m.height + 6)), np.float32)[3:-3, 3:-3] / 255
    for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
        dentro = np.minimum(dentro, np.roll(alfa, (dy, dx), (0, 1)))
    c *= (0.45 + 0.55 * dentro)[..., None]
    return Image.fromarray((np.dstack([c, alfa]) * 255 + 0.5).astype(np.uint8), "RGBA")


def main() -> None:
    pasta = Path(sys.argv[1])
    dados, escada = {}, Image.new("RGBA", (CELA * 4, CELA * 3), (0, 0, 0, 0))
    for k, tier in enumerate(TIERS):
        pecas, junto = [], Image.new("RGBA", (LADO, LADO), (0, 0, 0, 0))
        for f in sorted((pasta / tier).glob("*.png")):
            im = acaba(Image.open(f))
            casa = f.stem.split("_", 1)[1]
            junto = Image.alpha_composite(junto, im)
            if casa.startswith("pena"):
                junto = Image.alpha_composite(junto, ImageOps.mirror(im))
            caixa = Image.fromarray(((np.asarray(im)[..., 3] > 3) * 255).astype(np.uint8)).getbbox()
            caixa = (max(0, caixa[0] - 1), max(0, caixa[1] - 1), min(LADO, caixa[2] + 1), min(LADO, caixa[3] + 1))
            pecas.append([casa, caixa, im.crop(caixa)])
        # Prateleiras: as mais altas primeiro.
        x = y = alta = 0
        sitio = {}
        for casa, caixa, im in sorted(pecas, key=lambda p: -p[2].height):
            if x + im.width > LARGO:
                x, y, alta = 0, y + alta + 2, 0
            sitio[casa] = (x, y)
            x, alta = x + im.width + 2, max(alta, im.height)
        folha = Image.new("RGBA", (LARGO, -(-(y + alta) // 4) * 4), (0, 0, 0, 0))
        for casa, caixa, im in pecas:
            folha.paste(im, sitio[casa])
        folha.save(OUT / f"{tier}.webp", quality=92, alpha_quality=100, method=6)
        dados[tier] = [{"casa": casa, "folha": [*sitio[casa], im.width, im.height], "em": [caixa[0], caixa[1]]} for casa, caixa, im in pecas]
        escada.paste(junto.resize((CELA, CELA), Image.LANCZOS), (k % 4 * CELA, k // 4 * CELA))
        print(tier, folha.size, (OUT / f"{tier}.webp").stat().st_size // 1024, "KB")
    escada.save(OUT / "escada.webp", quality=92, alpha_quality=100, method=6)
    (OUT / "emblemas.json").write_text(json.dumps(dados, separators=(",", ":")), encoding="utf-8")


if __name__ == "__main__":
    main()
