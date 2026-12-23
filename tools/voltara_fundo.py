#!/usr/bin/env python3
"""A altura do terreno de Voltara numa imagem (art/voltara/fundo.res, feita por tools/voltara_fundo.gd): é por ela que a água
sabe a profundidade (as margens claras, a espuma) sem ler o ecrã.

    python3 tools/voltara_fundo.py [lado]      escreve .qa/fundo.f16 (lado x lado, meia precisão, em metros)
    godot --headless --path . -s tools/voltara_fundo.gd

Só precisa de numpy (e de numba, se houver: fica muito mais rápido).
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

try:
    from numba import njit
except ImportError:
    def njit(f):
        return f

ROOT = Path(__file__).resolve().parents[1]
HALF = 600.0
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def triangles(path, keep):
    raw = path.read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    doc, base = json.loads(raw[20:20 + n]), 20 + n + 8

    def accessor(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        t, c = TYPES[a["componentType"]], WIDTH[a["type"]]
        return np.frombuffer(raw, t, a["count"] * c, base + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
    out = []
    for mesh in doc["meshes"]:
        if keep(mesh["name"]):
            for p in mesh["primitives"]:
                out.append(accessor(p["attributes"]["POSITION"]).astype(np.float64)[accessor(p["indices"]).reshape(-1, 3).astype(int)])
    return np.concatenate(out)


@njit
def raster(tri, side, low, high):
    """A superfície mais alta até `high` metros em cada ponto (o que passa por cima, como as pontes, não conta)."""
    img = np.full((side, side), low)
    k = side / (2.0 * HALF)
    for t in range(tri.shape[0]):
        x0, z0, x1, z1, x2, z2 = ((tri[t, 0, 0] + HALF) * k - 0.5, (tri[t, 0, 2] + HALF) * k - 0.5, (tri[t, 1, 0] + HALF) * k - 0.5,
                                  (tri[t, 1, 2] + HALF) * k - 0.5, (tri[t, 2, 0] + HALF) * k - 0.5, (tri[t, 2, 2] + HALF) * k - 0.5)
        det = (x1 - x0) * (z2 - z0) - (x2 - x0) * (z1 - z0)
        if abs(det) < 1e-9:
            continue
        for j in range(max(0, int(np.ceil(min(z0, z1, z2)))), min(side - 1, int(np.floor(max(z0, z1, z2)))) + 1):
            for i in range(max(0, int(np.ceil(min(x0, x1, x2)))), min(side - 1, int(np.floor(max(x0, x1, x2)))) + 1):
                u = ((i - x0) * (z2 - z0) - (x2 - x0) * (j - z0)) / det
                v = ((x1 - x0) * (j - z0) - (i - x0) * (z1 - z0)) / det
                if u >= -1e-6 and v >= -1e-6 and u + v <= 1.000001:
                    y = tri[t, 0, 1] + u * (tri[t, 1, 1] - tri[t, 0, 1]) + v * (tri[t, 2, 1] - tri[t, 0, 1])
                    if y <= high and y > img[j, i]:
                        img[j, i] = y
    return img


def main():
    side = int(sys.argv[1]) if len(sys.argv) > 1 else 1024
    tri = triangles(ROOT / "art" / "voltara" / "mapa.glb", lambda name: name.startswith("bloco"))
    # O bloco da maquete tem uma base a 75 m de fundo: não é o fundo do mar.
    tri = tri[tri[:, :, 1].min(1) > -60.0]
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    tri = tri[np.abs(n[:, 1]) > 0.05 * np.linalg.norm(n, axis=1)]
    img = raster(tri, side, -30.0, 400.0)
    (ROOT / ".qa").mkdir(exist_ok=True)
    img.astype("<f2").tofile(ROOT / ".qa" / "fundo.f16")
    print("FUNDO", side, img.min(), img.max(), "água", round(float((img < 0).mean()), 3))


if __name__ == "__main__":
    main()
