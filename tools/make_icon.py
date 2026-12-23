"""Ícone da app a partir de um rosto (art/icon/<nome>_face.png, de tools/render_icon.gd).

    python3 tools/make_icon.py [nome] [fundo] [pasta]       # por omissão, broto e noite, em art/icon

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
# Os fundos, da luz por trás da cabeça à borda.
BACKS = {
    "floresta": [(86, 150, 78), (26, 66, 44), (8, 22, 17)],
    "noite": [(82, 146, 214), (26, 54, 116), (9, 17, 44)],
    "menta": [(255, 255, 250), (229, 242, 224), (184, 213, 188)],
    "turquesa": [(134, 238, 220), (32, 164, 156), (12, 82, 104)],
}


def background(size, tones):
    near, half, far = tones
    bg = Image.new("RGB", (size, size))
    put = bg.load()
    for y in range(size):
        for x in range(size):
            d = math.hypot(x / size - 0.5, y / size - 0.46) / 0.52
            a, b, t = (near, half, d / 0.55) if d < 0.55 else (half, far, min((d - 0.55) / 0.55, 1.0))
            t = t * t * (3 - 2 * t)
            put[x, y] = tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
    return bg.convert("RGBA")


def main():
    name = sys.argv[1] if len(sys.argv) > 1 else "broto"
    tones = BACKS[sys.argv[2] if len(sys.argv) > 2 else "noite"]
    out = Path(sys.argv[3]) if len(sys.argv) > 3 else ICON
    face = Image.open(ICON / f"{name}_face.png").convert("RGBA")
    alpha = face.getchannel("A")
    # Pequeno no ecrã do telemóvel, o rosto pede mais cor e contraste do que no jogo.
    rgb = ImageEnhance.Contrast(ImageEnhance.Color(face.convert("RGB")).enhance(1.55)).enhance(1.10)
    face = Image.merge("RGBA", (*rgb.split(), alpha))
    # Uma sombra por trás solta a cabeça do fundo.
    shade = Image.new("RGBA", face.size, (*(v // 3 for v in tones[2]), 0))
    shade.putalpha(ImageChops.offset(alpha, 0, 14).filter(ImageFilter.GaussianBlur(20)).point(lambda v: int(v * 0.55)))
    front = Image.alpha_composite(shade, face).resize((SIDE, SIDE), Image.LANCZOS)
    front.save(out / f"{name}_foreground.png")
    back = background(SIDE, tones)
    back.save(out / f"{name}_background.png")
    # De uma cor só (os ícones com o tema do Android): o ecrã da cara fica vazado, com os olhos e a boca.
    seen = rgb.convert("L").point(lambda v: max(0, min(255, int((v - 40) * 3.2))))
    mono = Image.new("RGBA", face.size, (255, 255, 255, 0))
    mono.putalpha(ImageChops.multiply(alpha, seen))
    mono.resize((SIDE, SIDE), Image.LANCZOS).save(out / f"{name}_monochrome.png")
    edge = (SIDE - SHOWN) // 2
    whole = Image.alpha_composite(back, front).crop((edge, edge, SIDE - edge, SIDE - edge)).resize((192, 192), Image.LANCZOS)
    mask = Image.new("L", (768, 768), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 767, 767], 168, fill=255)
    icon = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
    icon.paste(whole, (0, 0), mask.resize((192, 192), Image.LANCZOS))
    icon.save(out / f"{name}_icon.png")
    print("ICON", out / f"{name}_icon.png")


if __name__ == "__main__":
    main()
