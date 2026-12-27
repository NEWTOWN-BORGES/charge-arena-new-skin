"""Os bichos da ESTUFA VIVA (art/fps/estufa/bichos.glb): borboleta, arara poisada e a voar, carpa, rã e libélula.

    python3 tools/blender/estufa_bichos.py

A frente é +y (no jogo, -z). A cor vai nos vértices; em UV vai o que o sombreador (shaders/tactic_bicho.gdshader) mexe:
u = quanto essa parte bate (0 no corpo, 1 na ponta da asa ou da cauda), v = o lado (0 esquerda, 1 direita)."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "art" / "fps" / "estufa" / "bichos.glb"
PI, TAU = math.pi, math.tau


def cor(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))


class Bicho:
    def __init__(self, nome):
        self.nome = nome
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Cor")
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.liso = []

    def faces(self, pts, faces, c, bate=None, liso=True):
        vs = [self.bm.verts.new(p) for p in pts]
        for f in faces:
            g = self.bm.faces.new([vs[i] for i in f])
            g.smooth = liso
            for l, i in zip(g.loops, f):
                k = c(Vector(pts[i])) if callable(c) else c
                l[self.col] = (*k, 1.0)
                w = bate(Vector(pts[i])) if bate else 0.0
                l[self.uv].uv = (w, 0.5 + 0.5 * (1 if pts[i][0] > 0 else -1 if pts[i][0] < 0 else 0))

    def ovo(self, c, r, tom, rot=(0, 0, 0), n=10, m=7, bate=None):
        """Um elipsoide."""
        q = Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X")
        pts, faces = [], []
        for j in range(m + 1):
            t = PI * j / m
            for i in range(n):
                a = TAU * i / n
                p = Vector((math.sin(t) * math.cos(a) * r[0], math.sin(t) * math.sin(a) * r[1], math.cos(t) * r[2]))
                pts.append(tuple(q @ p + Vector(c)))
        for j in range(m):
            for i in range(n):
                a, b = j * n + i, j * n + (i + 1) % n
                f = (a, a + n, b + n, b)
                if j == 0:
                    f = (a, a + n, b + n)
                elif j == m - 1:
                    f = (a, a + n, b)
                faces.append(f)
        self.faces(pts, faces, tom, bate)

    def tubo(self, pts, rs, tom, n=6, bate=None):
        pts = [Vector(p) for p in pts]
        vs, faces = [], []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            u = d.cross(Vector((0.31, 0.2, 0.93))).normalized()
            w = d.cross(u)
            for k in range(n):
                a = TAU * k / n
                vs.append(tuple(p + (u * math.cos(a) + w * math.sin(a)) * rs[i]))
        for i in range(len(pts) - 1):
            for k in range(n):
                faces.append((i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k))
        self.faces(vs, faces, tom, bate)

    def folha(self, contorno, z, tom, bate, dobra=0.0):
        """Uma chapa (asa, barbatana): contorno (x, y)."""
        c = (sum(p[0] for p in contorno) / len(contorno), sum(p[1] for p in contorno) / len(contorno))
        pts = [(c[0], c[1], z + dobra)] + [(x, y, z) for x, y in contorno]
        n = len(contorno)
        self.faces(pts, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], tom, bate, False)

    def fim(self):
        me = bpy.data.meshes.new("b_" + self.nome)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new("b_" + self.nome, me)
        bpy.context.scene.collection.objects.link(o)
        print(self.nome, len(me.polygons), "triângulos")
        return o


def espelha(pts):
    return [(-x, y) for x, y in pts][::-1]


def encolhe(pts, k, c=None):
    c = c or (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))
    return [(c[0] + (x - c[0]) * k, c[1] + (y - c[1]) * k) for x, y in pts]


def borboleta():
    b = Bicho("borboleta")
    preto, laranja, claro, branco = cor("#241c1c"), cor("#ff8a1e"), cor("#ffc23a"), cor("#fff6e6")
    w = lambda p: min(1.0, abs(p.x) / 0.15)
    frente = [(0.006, 0.030), (0.030, 0.075), (0.085, 0.112), (0.138, 0.108), (0.150, 0.080), (0.128, 0.042), (0.090, 0.010), (0.040, -0.004), (0.006, 0.004)]
    tras = [(0.006, 0.006), (0.045, 0.000), (0.092, -0.010), (0.112, -0.042), (0.096, -0.078), (0.062, -0.094), (0.030, -0.074), (0.010, -0.030)]
    for asa, c1, c2 in ((frente, laranja, claro), (tras, claro, laranja)):
        for s in (1, -1):
            a = asa if s > 0 else espelha(asa)
            k = (0.045 * s, 0.028 if asa is frente else -0.02)
            b.folha(a, 0.0, preto, w)
            for dz in (0.0012, -0.0012):
                b.folha(encolhe(a, 0.80, k), dz, c1, w)
                b.folha(encolhe(a, 0.42, (0.050 * s, k[1] + 0.012 * (1 if asa is frente else -1))), dz * 2, c2, w)
                for q in ((0.128, 0.094), (0.137, 0.074), (0.112, 0.103)) if asa is frente else ((0.100, -0.052), (0.086, -0.078)):
                    r = 0.006
                    b.folha([(q[0] * s + r * math.cos(TAU * i / 5), q[1] + r * math.sin(TAU * i / 5)) for i in range(5)], dz * 2.4, branco, w)
    b.ovo((0, 0.012, 0.0), (0.009, 0.046, 0.009), preto, n=6, m=5)
    b.ovo((0, 0.062, 0.002), (0.010, 0.011, 0.010), preto, n=6, m=4)
    for s in (-1, 1):
        b.tubo([(0.003 * s, 0.068, 0.006), (0.016 * s, 0.098, 0.022), (0.026 * s, 0.112, 0.024)], [0.0015, 0.0011, 0.0026], preto, 3)
    return b.fim()


VERMELHO, AMARELO, AZUL, VERDE, BRANCO, PRETO, OSSO = (cor(c) for c in ("#e2332a", "#ffc42e", "#2467c8", "#2f9a58", "#f7efe2", "#26211f", "#e9dcc0"))


def _cabeca(b, c, vira=0.0):
    x, y, z = c
    b.ovo((x, y, z), (0.062, 0.070, 0.066), VERMELHO, n=12, m=8)
    for s in (-1, 1):
        b.ovo((x + 0.047 * s, y + 0.030, z + 0.002), (0.020, 0.034, 0.030), BRANCO, n=8, m=5)
        b.ovo((x + 0.063 * s, y + 0.030, z + 0.012), (0.007, 0.010, 0.010), PRETO, n=6, m=4)
    b.tubo([(x, y + 0.045, z + 0.016), (x, y + 0.088, z + 0.010), (x, y + 0.108, z - 0.022), (x, y + 0.100, z - 0.050)], [0.036, 0.030, 0.018, 0.003], OSSO, 8)
    b.tubo([(x, y + 0.050, z - 0.022), (x, y + 0.078, z - 0.032), (x, y + 0.082, z - 0.042)], [0.024, 0.017, 0.004], PRETO, 7)


def arara():
    """Poisada: os pés em z = 0, a cauda a cair para trás."""
    b = Bicho("arara")
    b.ovo((0, -0.005, 0.150), (0.078, 0.082, 0.135), VERMELHO, (0.32, 0, 0), 12, 8)
    b.ovo((0, 0.040, 0.258), (0.056, 0.060, 0.070), VERMELHO, (0.1, 0, 0), 10, 7)
    _cabeca(b, (0, 0.066, 0.330))
    for s in (-1, 1):
        w = lambda p: max(0.0, min(1.0, (0.28 - p.z) / 0.34))
        for k, (tom, L, dz) in enumerate(((AZUL, 1.0, 0.0), (VERDE, 0.72, 0.004), (AMARELO, 0.50, 0.008), (VERMELHO, 0.30, 0.012))):
            pts, faces = [], []
            for i in range(6):
                v = i / 5
                y = -0.005 - 0.165 * v * L - 0.02
                z = 0.250 - 0.265 * v * L
                larg = 0.050 * math.sin(PI * min(1, 0.22 + v * 0.80)) + 0.004
                for q in (-1, 0, 1):
                    pts.append((s * (0.076 + dz + 0.012 * (1 - q * q) - 0.030 * v * L), y + q * larg * 0.85, z + q * larg * 0.55))
            for i in range(5):
                for j in range(2):
                    a_ = i * 3 + j
                    faces.append((a_, a_ + 1, a_ + 4, a_ + 3) if s > 0 else (a_ + 3, a_ + 4, a_ + 1, a_))
            b.faces(pts, faces, tom, w)
    for k, (x, tom, L) in enumerate(((0.0, VERMELHO, 1.0), (0.018, AZUL, 0.86), (-0.018, AZUL, 0.86), (0.032, AZUL, 0.62), (-0.032, AZUL, 0.62))):
        b.faces([(x - 0.013, -0.075, 0.075), (x + 0.013, -0.075, 0.075), (x + 0.012, -0.075 - 0.16 * L, 0.075 - 0.27 * L), (x, -0.075 - 0.185 * L, 0.075 - 0.325 * L), (x - 0.012, -0.075 - 0.16 * L, 0.075 - 0.27 * L)], [(0, 1, 2, 3, 4)], tom, None, False)
    for s in (-1, 1):
        b.tubo([(0.030 * s, 0.010, 0.055), (0.032 * s, 0.020, 0.012)], [0.014, 0.010], PRETO, 6)
        for a in (-0.4, 0.0, 0.4):
            b.tubo([(0.032 * s, 0.018, 0.010), (0.032 * s + 0.03 * math.sin(a), 0.055, 0.010), (0.032 * s + 0.034 * math.sin(a), 0.066, -0.004)], [0.008, 0.007, 0.003], PRETO, 5)
    return b.fim()


def arara_voa():
    b = Bicho("arara_voa")
    b.ovo((0, 0.0, 0.0), (0.075, 0.155, 0.070), VERMELHO, (0, 0, 0), 12, 8)
    _cabeca(b, (0, 0.175, 0.020))
    w = lambda p: min(1.0, max(0.0, abs(p.x) - 0.05) / 0.5)
    faixas = ((0.00, 0.30, VERMELHO), (0.30, 0.52, AMARELO), (0.52, 0.72, VERDE), (0.72, 1.0, AZUL))
    for s in (-1, 1):
        for t0, t1, tom in faixas:
            pts, faces = [], []
            n = 9
            for i in range(n + 1):
                v = i / n
                x = 0.05 + 0.53 * v
                fr = 0.105 - 0.035 * v + 0.055 * math.sin(PI * min(v * 1.25, 1.0)) - 0.10 * max(0.0, v - 0.7) ** 1.0
                tr = -0.075 - 0.095 * math.sin(PI * (0.25 + 0.55 * v)) + 0.13 * v * v
                dente = 0.018 * (1 if i % 2 else -1) * v if t1 == 1.0 else 0.0
                for t in (t0, t1):
                    pts.append((s * x, fr + (tr - fr) * t - (dente if t == 1.0 else 0.0), 0.022 + 0.02 * math.sin(PI * t) * (1 - v)))
            for i in range(n):
                a = i * 2
                faces.append((a, a + 1, a + 3, a + 2) if s < 0 else (a + 2, a + 3, a + 1, a))
            b.faces(pts, faces, tom, w, False)
    for k, (x, tom, L) in enumerate(((0.0, VERMELHO, 1.0), (0.022, AZUL, 0.86), (-0.022, AZUL, 0.86), (0.040, AZUL, 0.64), (-0.040, AZUL, 0.64))):
        b.faces([(x * 0.6 - 0.013, -0.12, 0.004), (x * 0.6 + 0.013, -0.12, 0.004), (x + 0.014, -0.12 - 0.30 * L, -0.012), (x, -0.12 - 0.36 * L, -0.016), (x - 0.014, -0.12 - 0.30 * L, -0.012)], [(0, 1, 2, 3, 4)], tom, None, False)
    return b.fim()


def carpa():
    """Vista de cima, quase rasa: nada à flor da água."""
    b = Bicho("carpa")
    laranja, branco, agua = cor("#f26a1c"), cor("#f4efe0"), cor("#2f9aa0")
    turva = lambda c: tuple(a * 0.80 + g * 0.20 for a, g in zip(c, agua))
    w = lambda p: max(0.0, min(1.0, (0.10 - p.y) / 0.34))

    def pinta(p):
        m = math.sin(p.y * 31.0 + 1.0) + math.sin(p.x * 47.0 + p.y * 13.0)
        return turva(branco if m > 0.55 else laranja)
    pts, faces = [], []
    n, m = 12, 6
    for i in range(n + 1):
        v = i / n
        larg = 0.062 * math.sin(PI * min(1.0, 0.10 + v * 0.86)) ** 0.75
        for k in range(m + 1):
            u = k / m * 2 - 1
            pts.append((larg * u, 0.21 - 0.40 * v, 0.014 * math.sqrt(max(0.0, 1 - u * u))))
    for i in range(n):
        for k in range(m):
            a = i * (m + 1) + k
            faces.append((a, a + m + 1, a + m + 2, a + 1))
    b.faces(pts, faces, pinta, w)
    b.folha([(0.0, -0.17), (0.050, -0.27), (0.030, -0.285), (0.0, -0.235), (-0.030, -0.285), (-0.050, -0.27)], 0.006, turva(laranja), w)
    for s in (-1, 1):
        a = [(0.052, 0.10), (0.115, 0.055), (0.092, 0.035), (0.050, 0.055)]
        b.folha(a if s > 0 else espelha(a), 0.004, turva(branco), w)
        a = [(0.045, -0.05), (0.080, -0.085), (0.062, -0.096), (0.040, -0.08)]
        b.folha(a if s > 0 else espelha(a), 0.004, turva(branco), w)
        b.ovo((0.026 * s, 0.170, 0.010), (0.006, 0.007, 0.005), PRETO, n=6, m=4)
    return b.fim()


def ra():
    b = Bicho("ra")
    verde, claro, amarelo = cor("#4fae3c"), cor("#8fd05a"), cor("#f2d24a")
    pele = lambda p: claro if p.z < 0.035 else (cor("#3c8f34") if math.sin(p.x * 70) * math.sin(p.y * 60) > 0.45 else verde)
    b.ovo((0, -0.01, 0.048), (0.052, 0.070, 0.040), pele, (0.35, 0, 0), 12, 8)
    b.ovo((0, 0.055, 0.066), (0.046, 0.040, 0.026), pele, (0.10, 0, 0), 12, 7)
    for s in (-1, 1):
        b.ovo((0.026 * s, 0.056, 0.094), (0.017, 0.017, 0.017), verde, n=9, m=6)
        b.ovo((0.031 * s, 0.066, 0.097), (0.011, 0.010, 0.012), amarelo, n=8, m=5)
        b.ovo((0.034 * s, 0.073, 0.098), (0.005, 0.005, 0.009), PRETO, n=6, m=4)
        b.tubo([(0.040 * s, -0.045, 0.042), (0.078 * s, 0.000, 0.050), (0.070 * s, -0.062, 0.016), (0.092 * s, -0.030, 0.008)], [0.022, 0.017, 0.012, 0.010], verde, 7)
        b.tubo([(0.036 * s, 0.032, 0.046), (0.056 * s, 0.044, 0.024), (0.050 * s, 0.062, 0.006)], [0.013, 0.010, 0.008], verde, 6)
        for x, y in ((0.050, 0.062), (0.092, -0.030)):
            for a in (-0.5, 0.0, 0.5):
                b.tubo([(x * s, y, 0.007), (x * s + 0.026 * math.sin(a) + 0.006 * s, y + 0.026 * math.cos(a), 0.004)], [0.005, 0.006], claro, 5)
    return b.fim()


def libelula():
    b = Bicho("libelula")
    azul, escuro, asa = cor("#1fb6c9"), cor("#0f5c78"), cor("#dff4f2")
    w = lambda p: min(1.0, abs(p.x) / 0.12)
    b.ovo((0, 0.030, 0), (0.012, 0.024, 0.013), escuro, n=8, m=5)
    b.tubo([(0, 0.012, 0.0), (0, -0.06, 0.004), (0, -0.13, -0.002)], [0.007, 0.0055, 0.0045], azul, 6)
    b.ovo((0, 0.060, 0.002), (0.013, 0.010, 0.010), escuro, n=8, m=5)
    for s in (-1, 1):
        b.ovo((0.010 * s, 0.064, 0.005), (0.009, 0.009, 0.009), cor("#7a2c1c"), n=7, m=5)
        for y0, L, q in ((0.036, 0.135, 0.012), (0.020, 0.125, -0.022)):
            a = [(0.006, y0 + 0.005), (0.045, y0 + q + 0.014), (L, y0 + q + 0.013), (L + 0.008, y0 + q), (L - 0.012, y0 + q - 0.013), (0.045, y0 + q - 0.012), (0.006, y0 - 0.004)]
            b.folha(a if s > 0 else espelha(a), 0.010, asa, w)
            m = [(L - 0.026, y0 + q + 0.013), (L - 0.006, y0 + q + 0.013), (L - 0.008, y0 + q + 0.006), (L - 0.026, y0 + q + 0.006)]
            b.folha(m if s > 0 else espelha(m), 0.0112, escuro, w)
    return b.fim()


bpy.ops.wm.read_factory_settings(use_empty=True)
obs = [f() for f in (borboleta, arara, arara_voa, carpa, ra, libelula)]
bpy.ops.object.select_all(action="DESELECT")
for o in obs:
    o.select_set(True)
bpy.context.view_layer.objects.active = obs[0]
if len(sys.argv) > 1 and sys.argv[1] == "ver":
    x = 0
    for o in obs:
        o.location.x = x
        s = {"b_borboleta": 2.6, "b_arara": 1.6, "b_arara_voa": 0.9, "b_carpa": 1.6, "b_ra": 4.0, "b_libelula": 3.0}[o.name]
        o.scale = (s, s, s)
        o.location.z = 0.5 if o.name == "b_arara" else 0.25
        x += 0.95
        m = bpy.data.materials.new("c")
        m.use_nodes = True
        a = m.node_tree.nodes.new("ShaderNodeVertexColor")
        m.node_tree.links.new(a.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs[0])
        o.data.materials.append(m)
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.7, 0.8, 0.85, 1)
    l = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "SUN"))
    l.data.energy = 2.5
    l.rotation_euler = (0.6, 0.3, 0.5)
    sc.collection.objects.link(l)
    c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    c.data.angle = 0.75
    c.location = (2.4, 4.9, 4.2)
    c.rotation_euler = (Vector((2.4, 0, 0.25)) - c.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(c)
    sc.camera = c
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 1100, 420
    sc.render.filepath = str(Path(sys.argv[2]).resolve())
    bpy.ops.render.render(write_still=True)
else:
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_normals=True, export_materials="NONE",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False)
    print("GUARDADO", OUT.stat().st_size // 1024, "KB")
