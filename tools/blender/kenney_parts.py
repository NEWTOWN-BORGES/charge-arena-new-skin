"""As peças de natureza da Kenney (Nature Kit 2.1, www.kenney.nl, CC0: assets/kenney/nature/License.txt).

Os modelos OBJ são lidos à mão (sem o importador do Blender): cada material do modelo passa a uma
cor da paleta do jogo (mais natural do que o verde-água e o laranja do pack), posta na cor dos
vértices. Assim, todas as peças de um bocado do mapa ficam numa só malha com um só material
(uma chamada de desenho por bocado), em vez de uma por cor.

    place(c, "tree_oak", (x, y, z), yaw, scale, tint=k, group="kenney")

`c` é o Chunks do brawl_scrapyard.py (c.paint junta a peça no bocado certo).
"""
from pathlib import Path

import bmesh
from mathutils import Matrix, Vector

DIR = Path(__file__).resolve().parent / "assets" / "kenney" / "nature"

# A paleta: cada material do Nature Kit numa cor do jogo (sRGB). As folhas e a relva por cima das
# falésias variam com a tinta da peça (`tint`), para a mata não ser toda do mesmo verde.
LEAF = ["3f8f45", "4a9a3f", "3a8650", "56a048", "2f7a44"]
LEAF_DARK = ["2f6b3a", "2a6440", "33703a", "2d6a46", "28603a"]
FALL = ["e0902f", "d9802a", "e8b13a", "f0b84a", "e09a40"]   # sem vermelho (com o tronco branco, parecia um cogumelo)
TOP = ["5b9a45", "4f8f3f", "64a24a", "568f44", "4a8a3c"]
PALETTE = {
    "woodBark": "7a5a3c", "woodBarkDark": "5e4532", "wood": "a87a4e", "woodDark": "7d5634",
    "woodInner": "d8b07a", "woodBirch": "e8e2d2",
    "dirt": "8a6a4c", "dirtDark": "6b4f36",
    "stone": "9a9ea6", "stoneDark": "71757e",
    "water": "5fa8d8", "_defaultMat": "c8c8c8",
    "colorRed": "d9443f", "colorRedDark": "a8323a", "colorWhite": "f4f0e8", "colorYellow": "ffc94a",
    "colorPurple": "b58cff", "colorTan": "e0b080", "corn": "f0c060",
}
# As cores por material que dependem da tinta.
TINTED = {"leafsGreen": LEAF, "leafsDark": LEAF_DARK, "leafsFall": FALL, "grass": TOP}

_CACHE = {}
STATS = {}    # peça → [vezes, faces] (o construtor mostra as que mais pesam)


def _lin(hexcode):
    return tuple((int(hexcode[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4))


def load(name):
    """[(material, vértices, faces)] do modelo `name` (OBJ, Y para cima, em unidades do pack)."""
    if name in _CACHE:
        return _CACHE[name]
    verts, groups, mat = [], {}, "_defaultMat"
    with open(DIR / (name + ".obj"), encoding="utf-8") as f:
        for line in f:
            if line.startswith("v "):
                a = line.split()
                verts.append((float(a[1]), float(a[2]), float(a[3])))
            elif line.startswith("usemtl"):
                mat = line.split()[1]
            elif line.startswith("f "):
                idx = []
                for tok in line.split()[1:]:
                    i = int(tok.split("/")[0])
                    idx.append(i - 1 if i > 0 else len(verts) + i)
                groups.setdefault(mat, []).append(idx)
    out = []
    for m, faces in groups.items():
        used = sorted({i for f in faces for i in f})
        remap = {i: n for n, i in enumerate(used)}
        out.append((m, [verts[i] for i in used], [[remap[i] for i in f] for f in faces]))
    _CACHE[name] = out
    return out


def extent(name):
    """A caixa do modelo (mín, máx) em unidades do pack."""
    pts = [v for _, vs, _ in load(name) for v in vs]
    lo = Vector((min(p[0] for p in pts), min(p[1] for p in pts), min(p[2] for p in pts)))
    hi = Vector((max(p[0] for p in pts), max(p[1] for p in pts), max(p[2] for p in pts)))
    return lo, hi


def color(mat, tint=0, colors=None):
    if colors and mat in colors:
        return _lin(colors[mat])
    if mat in TINTED:
        options = TINTED[mat]
        return _lin(options[tint % len(options)])
    return _lin(PALETTE.get(mat, "c8c8c8"))


def matrix(at, yaw=0.0, scale=1.0):
    s = scale if isinstance(scale, (tuple, list)) else (scale, scale, scale)
    return (Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y")
            @ Matrix.Diagonal((s[0], s[1], s[2], 1.0)))


def place(c, name, at, yaw=0.0, scale=1.0, tint=0, colors=None, group="kenney"):
    """Põe a peça `name` em `at` (metros do Godot), rodada `yaw` (rad) e à escala `scale` (número
    ou (x, y, z)). `colors` troca a cor de um material só nesta peça. Devolve a caixa no mundo
    (centro, tamanho) antes da rotação, para quem quiser a colisão."""
    bm = bmesh.new()
    layer = bm.loops.layers.float_color.new("Color")
    for mat, vs, faces in load(name):
        rgb = color(mat, tint, colors)
        rgba = (rgb[0], rgb[1], rgb[2], 1.0)
        bv = [bm.verts.new(v) for v in vs]
        for f in faces:
            try:
                face = bm.faces.new([bv[i] for i in f])
            except ValueError:
                continue
            for loop in face.loops:
                loop[layer] = rgba
    st = STATS.setdefault(name, [0, 0])
    st[0] += 1
    st[1] += len(bm.faces)
    c.paint(group, bm, matrix(at, yaw, scale))
    lo, hi = extent(name)
    s = scale if isinstance(scale, (tuple, list)) else (scale, scale, scale)
    size = Vector(((hi.x - lo.x) * s[0], (hi.y - lo.y) * s[1], (hi.z - lo.z) * s[2]))
    centre = Matrix.Rotation(yaw, 3, "Y") @ Vector(((hi.x + lo.x) * 0.5 * s[0], (hi.y + lo.y) * 0.5 * s[1], (hi.z + lo.z) * 0.5 * s[2]))
    return Vector(at) + centre, size


def dot(c, at, radius, hexcode, group="kdeco"):
    """Uma flor vista de cima: uma bolinha de 20 faces na cor `hexcode` (bem mais leve do que as
    flores do pack, que têm 50 a 150 faces)."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    layer = bm.loops.layers.float_color.new("Color")
    rgb = _lin(hexcode)
    for face in bm.faces:
        for loop in face.loops:
            loop[layer] = (rgb[0], rgb[1], rgb[2], 1.0)
    c.paint(group, bm, Matrix.Translation(Vector(at)))


def fit(name, width=None, height=None):
    """A escala que dá à peça a largura (o maior de x/z) ou a altura pedida (metros)."""
    lo, hi = extent(name)
    if height is not None:
        return height / max(hi.y - lo.y, 1e-4)
    return width / max(hi.x - lo.x, hi.z - lo.z, 1e-4)


def used():
    """Os modelos lidos nesta corrida (para copiar só esses para o repositório)."""
    return sorted(_CACHE)

