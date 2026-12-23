"""Junta as duas passagens de cozer_campo.gd (a pintura e as juntas) numa imagem só: tools/a15/campo/<arena>.webp, e o seu
.import (sem mexer na cor de onde não há juntas: é a transparência que as guarda). Uso: juntar_campo.py <pasta>"""
import glob, os, sys
from PIL import Image
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "campo")
model = open(os.path.join(here, "..", "..", "..", "art/arenas/farol_chao.jpg.import")).read()
for path in sorted(glob.glob(sys.argv[1] + "/*_cor.png")):
    name = os.path.basename(path)[:-8]
    picture = Image.open(path).convert("RGB")
    # Nunca transparente de todo: aí o WebP deita fora a cor.
    picture.putalpha(Image.open(path.replace("_cor.png", "_juntas.png")).convert("L").point(lambda v: 64 + v * 191 // 255))
    out = os.path.join(here, name + ".webp")
    picture.save(out, "WEBP", quality=88, method=3)
    text = model.replace("art/arenas/farol_chao.jpg", "art/arenas/leve/%s.webp" % name)
    lines = [l for l in text.split("\n") if not l.startswith(("uid=", "path=", "dest_files="))]
    text = "\n".join(lines).replace("process/fix_alpha_border=true", "process/fix_alpha_border=false")
    assert "process/fix_alpha_border=false" in text and "mipmaps/generate=true" in text and "compress/mode=1" in text
    open(out + ".import", "w").write(text)
