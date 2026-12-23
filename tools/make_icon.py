"""Ícone da app a partir de um rosto (art/icon/<nome>_face.png, de tools/render_icon.gd).

    python3 tools/make_icon.py [nome]        # por omissão, broto

O rosto vem na tela inteira do ícone adaptativo do Android, ao dobro do tamanho: a cabeça ao meio, onde todos os telemóveis a
mostram, e os ombros e as folhas a sair pelas bordas. Escreve a frente, o fundo e a versão de uma cor só (432 px) e o ícone
clássico de 192 px.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ICON = ROOT / "art" / "icon"
SIDE = 432
SHOWN = 288                       # o que um telemóvel mostra, no máximo: o meio da tela
LIGHT, WARM, DEEP = (255, 226, 138), (250, 178, 48), (226, 112, 22)     # o âmbar do jogo, da luz por trás da cabeça à borda


def background(size):
    bg = Image.new("RGB", (size, size))
    put = bg.load()
    for y in range(size):
        for x in range(size):
            d = math.hypot(x / size - 0.5, y / size - 0.46) / 0.52
            a, b, t = (LIGHT, WARM, d / 0.55) if d < 0.55 else (WARM, DEEP, min((d - 0.55) / 0.55, 1.0))
            t = t * t * (3 - 2 * t)
            put[x, y] = tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
    return bg.convert("RGBA")


def main():
    name = sys.argv[1] if len(sys.argv) > 1 else "broto"
    face = Image.open(ICON / f"{name}_face.png").convert("RGBA")
    alpha = face.getchannel("A")
    # Pequeno no ecrã do telemóvel, o rosto pede mais cor e contraste do que no jogo.
    rgb = ImageEnhance.Contrast(ImageEnhance.Color(face.convert("RGB")).enhance(1.55)).enhance(1.10)
    face = Image.merge("RGBA", (*rgb.split(), alpha))
    # Uma sombra quente por trás solta a cabeça do fundo.
    shade = Image.new("RGBA", face.size, (96, 40, 4, 0))
    shade.putalpha(ImageChops.offset(alpha, 0, 14).filter(ImageFilter.GaussianBlur(20)).point(lambda v: int(v * 0.55)))
    front = Image.alpha_composite(shade, face).resize((SIDE, SIDE), Image.LANCZOS)
    front.save(ICON / f"{name}_foreground.png")
    back = background(SIDE)
    back.save(ICON / f"{name}_background.png")
    # De uma cor só (os ícones com o tema do Android): o ecrã da cara fica vazado, com os olhos e a boca.
    seen = rgb.convert("L").point(lambda v: max(0, min(255, int((v - 40) * 3.2))))
    mono = Image.new("RGBA", face.size, (255, 255, 255, 0))
    mono.putalpha(ImageChops.multiply(alpha, seen))
    mono.resize((SIDE, SIDE), Image.LANCZOS).save(ICON / f"{name}_monochrome.png")
    edge = (SIDE - SHOWN) // 2
    whole = Image.alpha_composite(back, front).crop((edge, edge, SIDE - edge, SIDE - edge)).resize((192, 192), Image.LANCZOS)
    mask = Image.new("L", (768, 768), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 767, 767], 168, fill=255)
    icon = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    icon.paste(whole, (0, 0), mask.resize((192, 192), Image.LANCZOS))
    icon.save(ICON / f"{name}_icon.png")
    print("ICON", ICON / f"{name}_icon.png")


if __name__ == "__main__":
    main()
