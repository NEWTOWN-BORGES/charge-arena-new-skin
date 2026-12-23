"""Corta as vistas aprovadas dos cenários e amplia-as com traço limpo: fundos/<lugar>-<hora>-<vista>.jpg"""
import sys, os, time
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
import amplia
from casa import CASA
OUT = str(CASA / 'fundos') + '/'
BD = str(Path(__file__).resolve().parents[2]) + '/'
CUTS = {'avenida': (0, 340, 622, 930), 'casa-do-bit': (0, 339, 683, 1024), 'circuito-aurora': (0, 392, 678, 924), 'estadio': (0, 342, 684, 1024), 'universidade': (0, 335, 656, 926), 'posto-eclipse': (0, 340, 682, 1024)}
for job in sys.argv[1:]:
    t = time.time()
    if job.count('/') == 0:                       # um quadro limpo sem personagens: T1-C01-P01-Q01
        src = Image.open(f"{BD}art/story/comic/{job[:6]}/{job}.webp").convert('RGB'); name = job
    else:
        place, hour, view = job.split('/')
        im = Image.open(f'{BD}docs/bd/cenarios/{place}/{hour}.webp').convert('RGB')
        c = CUTS[place]; k = int(view)
        src = im.crop((5, c[k - 1] + 5, im.size[0] - 5, c[k] - 5)); name = f'{place}-{hour}-{view}'
    if os.path.exists(OUT + name + '.jpg'):
        continue
    amplia.amplia(src).save(OUT + name + '.jpg', quality=94)
    print(name, src.size, '%.0fs' % (time.time() - t), flush=True)
print('FIM', flush=True)
