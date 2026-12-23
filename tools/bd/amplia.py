"""Amplia um desenho 4x com a rede feita para desenhos (Real-ESRGAN anime, no processador), aos bocados.

    python3 amplia.py <entrada> <saída> [largura final]
"""
import sys, time
import numpy as np
from PIL import Image
import ncnn

from casa import CASA

BASE = str(CASA / "sr") + "/"
NAME = "realesrgan-x4plus-anime"
_net = None


def net():
    global _net
    if _net is None:
        _net = ncnn.Net()
        _net.opt.use_vulkan_compute = False
        _net.opt.num_threads = 3
        _net.load_param(BASE + NAME + ".param")
        _net.load_model(BASE + NAME + ".bin")
    return _net


def tile(a):
    """Um bocado RGB (h, w, 3) de 0 a 1 -> 4x."""
    ex = net().create_extractor()
    mem = np.ascontiguousarray(a.transpose(2, 0, 1).astype(np.float32))      # tem de ficar viva enquanto a rede a lê
    data = ncnn.Mat(mem).clone()
    ex.input("data", data)
    _, out = ex.extract("output")
    return np.array(out.clone(), copy=True).transpose(1, 2, 0).copy()


def amplia(img, side=192, pad=12):
    a = np.asarray(img.convert("RGB"), dtype=np.float32) / 255.0
    h, w, _ = a.shape
    big = np.pad(a, ((pad, pad), (pad, pad), (0, 0)), mode="reflect")
    out = np.zeros((h * 4, w * 4, 3), dtype=np.float32)
    for y in range(0, h, side):
        for x in range(0, w, side):
            hh, ww = min(side, h - y), min(side, w - x)
            t = tile(big[y:y + hh + 2 * pad, x:x + ww + 2 * pad])
            out[y * 4:(y + hh) * 4, x * 4:(x + ww) * 4] = t[pad * 4:(pad + hh) * 4, pad * 4:(pad + ww) * 4]
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))


if __name__ == "__main__":
    t0 = time.time()
    im = amplia(Image.open(sys.argv[1]))
    if len(sys.argv) > 3:
        w = int(sys.argv[3])
        im = im.resize((w, round(im.size[1] * w / im.size[0])), Image.LANCZOS)
    im.save(sys.argv[2], quality=95)
    print(sys.argv[2], im.size, "%.0fs" % (time.time() - t0))
