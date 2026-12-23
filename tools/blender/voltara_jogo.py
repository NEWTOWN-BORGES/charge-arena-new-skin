"""Voltara no jogo (fase 2): o mapa 3D exportado para o Godot, com a luz cozida nas cores.

    python3 tools/blender/voltara_mapa.py -- jogo [amostras] [instancias|cidade|mundo|robos_novos]

Com "instancias" no fim só refaz as árvores, os carros, os candeeiros e as nuvens
(instancias.glb e nuvens.glb), sem cozer o mapa outra vez; com "cidade" refaz o mapa, os
sítios e o mundo à volta (sem os robôs nem os protótipos); com "mundo" só o mundo à volta; com
"robos_novos" só as miniaturas dos robôs redesenhados (tools/export_voltara_pieces.gd -- robos_novos).

Segue o caminho dos mundos do jogo (tools/blender/bake_world.py): a luz do Cycles (sol, céu,
oclusão) fica nas cores dos vértices e o jogo desenha tudo sem luz
(shaders/voltara_baked.gdshader). O alfa da cor diz o tipo de superfície:
    0     normal
    0.25  fachada com janelas (o shader desenha-as a partir do UV em metros)
    0.5   torre de vidro
    1     luz ou néon (acende à noite, na Temporada 2)

Escreve em art/voltara/:
    mapa.glb        a cidade em 16 blocos (grelha 4x4), as arenas (e as da noite) e a água
    robos.glb       os rivais em miniatura, um nó por pele (robo_<pele>), com os pés na origem
    robos_novos.glb os robôs redesenhados, com mais pormenor (robo_<pele>_novo): só o S23 e o PC
    instancias.glb  árvores (cada uma em dois níveis: <nome> de longe e <nome>_perto), carros e
                    candeeiros (protótipos, na origem)
    nuvens.glb      as nuvens: uma só casca lisa cada, sem luz cozida (o jogo dá-lhes o shader)
    mapa.json       os sítios (em coordenadas do Godot: x, y para cima, z = -norte)
"""
import json
import math
import random
from pathlib import Path

import numpy as np
import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

import bake_world as bw
import voltara_layout as L
import voltara_mundo

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "voltara"
KIND = {"fachada": 0.25, "vidro": 0.5, "luz": 1.0, "neon": 1.0, "brilho": 1.0}
GRID = 4
ARENA_TRIS = 9000
ROBOT_TRIS = 1600
NEW_ROBOT_TRIS = 4200
TERRAIN_RATIO = 0.22
SPACING = 9.0
# As árvores em dois níveis (triângulos de longe, de perto) e as nuvens.
TREE_LOD = {"arvore": (90, 520), "pinheiro": (70, 340), "arbusto": (50, 240), "palmeira": (200, 320)}
CROWN_ROLES = {"leaf", "leaf2", "shell", "label"}
# Fino o bastante para guardar os sulcos entre os tufos (a copa lê-se como um cacho de bolas,
# como no render) e grosso o bastante para fundir as faces de dentro.
CROWN_VOXEL = 0.022
CLOUD_VOXEL = 0.03
CLOUD_TRIS = 1200
# O chão: sem sombras cozidas nenhumas (flatten_floors). Nas outras peças, só o que é piso
# (faces viradas para cima) perde as sombras.
GROUND = ("terreno", "estradas", "cidade_chao")
FLOOR_UP = 0.8
# Para onde está o sol (voltara_mapa.setup_light, 42° de altura) e a luz sem sombras.
SUN_TO = (-0.372, -0.644, 0.669)
AMBIENT = 0.42
DIRECT = 0.58
WALL_MIN = 0.8


def gd(x, y, z):
    """Blender (x leste, y norte, z cima) para Godot (x, y cima, z = -y)."""
    return [round(float(x), 2), round(float(z), 2), round(float(-y), 2)]


def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def select_only(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def apply_world(ob):
    """Põe a transformação do objeto (e dos pais) dentro da malha."""
    mw = ob.matrix_world.copy()
    if ob.data.users > 1:
        ob.data = ob.data.copy()
    ob.data.transform(mw)
    ob.parent = None
    ob.matrix_world = Matrix.Identity(4)


def join(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    select_only(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def decimate(ob, target, group=""):
    # Em várias passagens: o Decimate não desce abaixo de 2% de uma vez (uma casca fina do
    # Remesh tem dezenas de milhares de faces).
    n = tris(ob)
    for _ in range(4):
        if n <= target * 1.05:
            break
        mod = ob.modifiers.new("Decimate", "DECIMATE")
        mod.ratio = max(0.02, target / n)
        if group:
            mod.vertex_group = group
            mod.vertex_group_factor = 0.0
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
        clean(ob.data)
        n = tris(ob)
    return n


def sink_ground(V, ob):
    """O chão desce 1,2 m debaixo das estradas, ruas e passeios, e as bordas ficam por simplificar
    (fora do grupo "solto"). As estradas vão só 16 cm acima do chão: ao simplificar o terreno,
    os triângulos furavam-nas e pareciam estradas cortadas aos dentes. Já com a luz nas cores,
    por isso o tom do chão não muda."""
    me = ob.data
    co = np.zeros(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    ix = np.rint((co[:, 0] + L.HALF) / V.CELL).astype(int)
    iy = np.rint((co[:, 1] + L.HALF) / V.CELL).astype(int)
    vert = np.zeros((V.N, V.N), int)
    vert[iy, ix] = np.arange(len(co))
    old = co[vert, 2].astype(float)
    z = old.copy()
    edge = np.zeros((V.N, V.N), bool)
    for line, zs, half in V.MB.FITAS:
        lo, hi = line.min(0) - half - 4, line.max(0) + half + 4
        i0, i1 = np.searchsorted(V.XS, [lo[0], hi[0]])
        j0, j1 = np.searchsorted(V.XS, [lo[1], hi[1]])
        if i1 <= i0 or j1 <= j0:
            continue
        d, k, t = V.poly_dist(V.GX[j0:j1, i0:i1], V.GY[j0:j1, i0:i1], line)
        zt = zs[k] * (1 - t) + zs[np.minimum(k + 1, len(zs) - 1)] * t
        # Fora das pontes (o chão muito abaixo). A borda fica rente e o chão só sobe depois dela.
        near = old[j0:j1, i0:i1] > zt - 2.5
        mid = near & (d < half - 0.3)
        rim = near & ~mid & (d < half + 2.6)
        sub = z[j0:j1, i0:i1]
        sub[mid] = np.minimum(sub[mid], zt[mid] - 1.2)
        top = zt - 0.12 + 0.3 * np.maximum(d - half - 0.6, 0.0)
        sub[rim] = np.minimum(sub[rim], top[rim])
        edge[j0:j1, i0:i1] |= rim
    # A borda do mapa não desce: o mundo de fora encosta-se a ela.
    border = np.zeros((V.N, V.N), bool)
    border[[0, -1], :] = border[:, [0, -1]] = True
    z[border] = old[border]
    co[vert, 2] = z
    me.vertices.foreach_set("co", co.reshape(-1))
    me.update()
    group = ob.vertex_groups.new(name="solto")
    group.add([int(v) for v in vert[~edge]], 1.0, "REPLACE")
    V.log("chão afundado sob", len(V.MB.FITAS), "fitas; bordas guardadas:", int(edge.sum()), "vértices")


def ground_over(V, ob):
    """Quantos pontos das estradas ficam debaixo do chão (de quantos), e o pior, em metros."""
    me = ob.data
    tree = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [p.vertices[:] for p in me.polygons])
    bad, total, worst = 0, 0, 0.0
    for line, zs, half in V.MB.FITAS:
        _, nrm = V.polyline_frames(line)
        for i in range(len(line)):
            for side in (-(half - 0.25), 0.0, half - 0.25):
                x, y = line[i] + nrm[i] * side
                if max(abs(x), abs(y)) > L.HALF - 4:
                    continue
                hit = tree.ray_cast((x, y, zs[i] + 2.5), (0, 0, -1), 2.5)[0]
                total += 1
                if hit is not None and hit.z > zs[i] + 0.01:
                    bad += 1
                    worst = max(worst, hit.z - zs[i])
    return bad, total, worst


def clean(me):
    """Depois de simplificar: fora as faces degeneradas e os vértices soltos (malha válida)."""
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges[:])
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.validate(clean_customdata=False)


def to_point(objs):
    """A luz cozida por vértice (média dos cantos): o glTF partilha os vértices e o ficheiro
    encolhe (por canto, cada triângulo levava três vértices seus)."""
    for ob in objs:
        me = ob.data
        corner = corner_values(me, "bake")
        if corner is None:
            continue
        vi = np.zeros(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", vi)
        acc = np.zeros((len(me.vertices), 4), np.float64)
        cnt = np.zeros(len(me.vertices), np.float64)
        np.add.at(acc, vi, corner)
        np.add.at(cnt, vi, 1.0)
        acc /= np.maximum(cnt, 1.0)[:, None]
        attr = me.color_attributes.get("luz") or me.color_attributes.new("luz", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", acc.astype(np.float32).reshape(-1))
        me.color_attributes.remove(me.color_attributes["bake"])
        me.color_attributes.active_color_name = "luz"
        me.color_attributes.render_color_index = me.color_attributes.active_color_index


def lighten(objs):
    """As arenas com "clarear" no layout (o chão do jogo quase preto era uma mancha no mapa): a
    cor cozida, já em sRGB, elevada a esse número. O alfa (o tipo de superfície) não muda."""
    power = {"arena_" + a["id"]: a["clarear"] for a in L.ARENAS if a.get("clarear")}
    for ob in objs:
        p = power.get(ob.name.replace("_noite", ""))
        attr = ob.data.color_attributes.get("luz")
        if p is None or attr is None:
            continue
        vals = np.zeros(len(attr.data) * 4, np.float32)
        attr.data.foreach_get("color", vals)
        vals = vals.reshape(-1, 4)
        vals[:, :3] = np.clip(vals[:, :3], 0.0, 1.0) ** p
        attr.data.foreach_set("color", vals.reshape(-1))


# --------------------------------------------------------------------------------------
# O tipo de cada superfície, guardado num atributo por canto ("tipo") antes de cozer
# --------------------------------------------------------------------------------------
def corner_values(me, name):
    """Valores RGBA de um atributo de cor, por canto (aceita POINT ou CORNER)."""
    attr = me.color_attributes.get(name)
    if attr is None:
        return None
    vals = np.zeros(len(attr.data) * 4, np.float32)
    attr.data.foreach_get("color", vals)
    vals = vals.reshape(-1, 4)
    if attr.domain == "POINT":
        vi = np.zeros(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", vi)
        vals = vals[vi]
    return vals


def material_kind(mat):
    if mat is None:
        return 0.0
    base = mat.name.split(".")[0]
    if base in KIND:
        return KIND[base]
    if mat.use_nodes:
        bs = mat.node_tree.nodes.get("Principled BSDF")
        if bs is not None and not bs.inputs["Emission Strength"].is_linked:
            c = bs.inputs["Emission Color"].default_value
            if bs.inputs["Emission Strength"].default_value > 0.2 and max(c[0], c[1], c[2]) > 0.05:
                return 1.0
    return 0.0


def store_kind(ob):
    me = ob.data
    n = len(me.loops)
    kind = np.zeros(n, np.float32)
    # Por material de cada face.
    mats = [material_kind(m) for m in me.materials] or [0.0]
    mi = np.zeros(len(me.polygons), np.int32)
    me.polygons.foreach_get("material_index", mi)
    start = np.zeros(len(me.polygons), np.int32)
    total = np.zeros(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_start", start)
    me.polygons.foreach_get("loop_total", total)
    per_face = np.array(mats, np.float32)[np.minimum(mi, len(mats) - 1)]
    kind = np.repeat(per_face, total)
    # As peças do jogo: o alfa da cor é o acabamento (1 = luz).
    for name in ("Color", "cor"):
        vals = corner_values(me, name)
        if vals is not None:
            kind = np.maximum(kind, (vals[:, 3] > 0.9).astype(np.float32))
    attr = me.attributes.get("tipo") or me.attributes.new("tipo", "FLOAT", "CORNER")
    attr.data.foreach_set("value", kind[:n])


def plain_material():
    """Fachadas e vidros cozem só a cor da parede (as janelas faz o shader do jogo)."""
    m = bpy.data.materials.get("cozer_parede")
    if m is None:
        m = bpy.data.materials.new("cozer_parede")
        m.use_nodes = True
        nt = m.node_tree
        a = nt.nodes.new("ShaderNodeAttribute")
        a.attribute_name = "col"
        bs = nt.nodes["Principled BSDF"]
        nt.links.new(a.outputs["Color"], bs.inputs["Base Color"])
        bs.inputs["Roughness"].default_value = 0.85
    return m


def prepare_bake(objs):
    plain = plain_material()
    for ob in objs:
        store_kind(ob)
        me = ob.data
        for i, m in enumerate(me.materials):
            if m is not None and m.name.split(".")[0] in ("fachada", "vidro"):
                me.materials[i] = plain
        if me.color_attributes.get("bake") is None:
            me.color_attributes.new("bake", "FLOAT_COLOR", "CORNER")
        me.color_attributes.active_color_name = "bake"
        me.color_attributes.render_color_index = me.color_attributes.active_color_index


def bake_albedo(objs, samples=4):
    """A cor dos materiais sem luz nenhuma (o Cycles coze só a cor do difuso) para "albedo"."""
    for ob in objs:
        me = ob.data
        if me.color_attributes.get("albedo") is None:
            me.color_attributes.new("albedo", "FLOAT_COLOR", "CORNER")
        me.color_attributes.active_color_name = "albedo"
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.render.bake.target = "VERTEX_COLORS"
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, target="VERTEX_COLORS")
    for ob in objs:
        ob.data.color_attributes.active_color_name = "bake"


def flatten_floors(objs):
    """O chão e tudo o que é piso sem sombras cozidas. Em vértices, a sombra de um lancil, de um
    prédio ou de uma árvore espalhava-se pelos triângulos todos à volta: no jogo eram manchas
    pretas em triângulo e em retângulo no chão. Os pisos ficam com a cor do material e uma luz
    de sol sem sombras (o céu mais o sol pela inclinação da face, à altura das partes ao sol
    da cozedura). As paredes guardam a luz cozida, mas nunca abaixo de WALL_MIN dessa luz sem
    sombras (o pé das paredes ia até ao preto). O terreno inteiro é piso, com as normais lisas:
    as encostas continuam a ler-se pela luz do sol."""
    sun = np.array(SUN_TO, np.float32)
    weights = np.array([0.2126, 0.7152, 0.0722], np.float32)
    ks = {}
    for ob in objs:
        me = ob.data
        lit = corner_values(me, "bake")
        alb = corner_values(me, "albedo")
        if lit is None or alb is None or not len(me.polygons):
            continue
        n = len(me.loops)
        vi = np.zeros(n, np.int32)
        me.loops.foreach_get("vertex_index", vi)
        total = np.zeros(len(me.polygons), np.int32)
        me.polygons.foreach_get("loop_total", total)
        fn = np.zeros(len(me.polygons) * 3, np.float32)
        me.polygons.foreach_get("normal", fn)
        rot = np.array(ob.matrix_world.to_3x3().normalized(), np.float32)
        face = np.repeat(fn.reshape(-1, 3), total, axis=0) @ rot.T
        ground = ob.name in GROUND
        if ob.name == "terreno":
            vn = np.zeros(len(me.vertices) * 3, np.float32)
            me.vertices.foreach_get("normal", vn)
            normal = vn.reshape(-1, 3)[vi] @ rot.T
        else:
            normal = face
        normal /= np.maximum(np.linalg.norm(normal, axis=1), 1e-6)[:, None]
        floor = np.ones(n, bool) if ground else face[:, 2] > FLOOR_UP * np.linalg.norm(face, axis=1)
        light = AMBIENT + DIRECT * np.clip(normal @ sun, 0.0, None)
        target = alb[:, :3] * light[:, None]
        tl = target @ weights
        ll = lit[:, :3] @ weights
        pick = floor & (tl > 1e-4)
        if not pick.any():
            pick = tl > 1e-4
        if not pick.any():
            continue
        # A altura certa: a das partes ao sol na cozedura (as sombras ficam abaixo deste ponto).
        k = float(np.percentile(ll[pick] / tl[pick], 80))
        ks[ob.name] = k
        if k < 0.5:
            # Uma peça fechada, sem sol (a mina, debaixo da terra): fica com a cozedura.
            continue
        lit[floor, :3] = target[floor] * k
        wall = ~floor
        lit[wall, :3] = np.maximum(lit[wall, :3], target[wall] * k * WALL_MIN)
        me.color_attributes["bake"].data.foreach_set("color", lit.astype(np.float32).reshape(-1))
        print("[pisos] %s: %d de %d cantos sem sombra (luz x%.2f)" % (ob.name, int(floor.sum()), n, k))
    return ks


def finish_colors(objs):
    """A luz em 8 bits (metade e sRGB, como bake_world.encode) e o tipo no alfa."""
    bw.encode(objs)
    for ob in objs:
        me = ob.data
        attr = me.color_attributes["bake"]
        vals = np.zeros(len(attr.data) * 4, np.float32)
        attr.data.foreach_get("color", vals)
        vals = vals.reshape(-1, 4)
        kind = np.zeros(len(me.loops), np.float32)
        t = me.attributes.get("tipo")
        if t is not None:
            t.data.foreach_get("value", kind)
        vals[:, 3] = kind
        attr.data.foreach_set("color", vals.reshape(-1))


# --------------------------------------------------------------------------------------
# O mapa
# --------------------------------------------------------------------------------------
def import_arena(V, T, a, piece, suffix, coll):
    path = V.piece_path(piece)
    if not path.exists():
        V.log("falta a peça", path)
        return None
    obs = V.import_glb(path)
    hx, hy = a["corte"]
    world_mat = V.MAT["mundo"]()
    keep = []
    for o in obs:
        base = o.name.split(".")[0]
        if base.startswith(("colisao", "guarda")) or "colonly" in base or base in ("Cube", "teto"):
            bpy.data.objects.remove(o)
            continue
        for m in o.data.materials:
            V.fix_dark_material(m)
        if o.data.color_attributes.get("Color") is not None:
            o.data.materials.clear()
            o.data.materials.append(world_mat)
            o.data.polygons.foreach_set("material_index", np.zeros(len(o.data.polygons), np.int32))
        if V.crop(o, hx, hy, -3.0 if piece.startswith("cidade") else None) == 0:
            bpy.data.objects.remove(o)
            continue
        coll.objects.link(o)
        keep.append(o)
    if not keep:
        return None
    place = Matrix.Translation((a["x"], a["y"], V.arena_z(T, a))) @ Matrix.Rotation(math.radians(a["rot"]), 4, "Z") @ Matrix.Scale(a["escala"], 4)
    for o in keep:
        o.data.transform(place)
    ob = join(keep, "arena_%s%s" % (a["id"], suffix))
    decimate(ob, ARENA_TRIS)
    return ob


def build_map(V, samples):
    T = V.build_scene({"estradas", "bairros", "marcos"})
    V.nature(T)
    assert V.tidy_scatter(T, T.ex) == 0, "há peças sobrepostas no mapa"
    # (Um ponto ou outro no portão das ruínas do Posto Eclipse, onde a estrada entra.)
    over = V.covered(T)
    assert sum(len(v) for v in over.values()) <= 4, "há edifícios em cima de estradas: %s" % over
    coll = bpy.data.collections.new("arenas")
    bpy.context.scene.collection.children.link(coll)
    day, night = [], []
    for a in L.ARENAS:
        if a["peca"].startswith("proc:") or a["z"] == "espaco":
            continue
        ob = import_arena(V, T, a, a["peca"], "", coll)
        if ob is not None:
            day.append(ob)
        if a["noite"] != a["peca"]:
            ob = import_arena(V, T, a, a["noite"], "_noite", coll)
            if ob is not None:
                night.append(ob)
    water = [o for o in bpy.data.objects if o.name in ("mar", "rio")]
    static = [o for o in bpy.data.objects if o.type == "MESH" and o not in water and o not in day and o not in night]
    for ob in static:
        apply_world(ob)
    for name in ("estradas", "cidade_chao"):
        ob = bpy.data.objects.get(name)
        if ob is not None:
            bw.densify(ob.data, 7.0)
    bakeable = static + day + night
    prepare_bake(bakeable)
    # Primeiro a cidade e as arenas de dia (as da noite escondidas), depois as da noite.
    for o in water + night:
        o.hide_render = True
    V.log("a cozer", len(static) + len(day), "objetos")
    bw.bake(static + day, samples)
    for o in night:
        o.hide_render = False
    for o in day:
        o.hide_render = True
    if night:
        V.log("a cozer as arenas da noite", len(night))
        bw.bake(night, samples)
    for o in day + water:
        o.hide_render = False
    bake_albedo(bakeable)
    # O fator de luz do terreno vai também para o mundo à volta (voltara_mundo.py).
    V.LUZ_TERRENO = flatten_floors(bakeable).get("terreno")
    finish_colors(bakeable)
    terrain = bpy.data.objects["terreno"]
    sink_ground(V, terrain)
    V.log("terreno", tris(terrain), "->", decimate(terrain, int(tris(terrain) * TERRAIN_RATIO), "solto"))
    terrain.vertex_groups.clear()
    bad, total, worst = ground_over(V, terrain)
    V.log("chão por cima das estradas:", bad, "de", total, "pontos, pior %.2f m" % worst)
    assert bad <= total * 0.002, "o chão fura as estradas"
    # Todas as peças com a camada de UV antes de juntar: o terreno não a tem e, ao juntar, a
    # cidade ficava sem ela (e o jogo sem janelas nas casas).
    for ob in static:
        if ob.data.uv_layers.get("UVMap") is None:
            ob.data.uv_layers.new(name="UVMap")
        ob.data.uv_layers.active = ob.data.uv_layers["UVMap"]
    city = join(static, "cidade_toda")
    to_point([city] + day + night)
    lighten(day + night)
    chunks = split_chunks(city)
    for o in water:
        apply_world(o)
        for name in [a.name for a in o.data.color_attributes]:
            o.data.color_attributes.remove(o.data.color_attributes[name])
    OUT.mkdir(parents=True, exist_ok=True)
    export(chunks + day + night + water, OUT / "mapa.glb")
    total = sum(tris(o) for o in chunks + day + night + water)
    V.log("MAPA", len(chunks), "blocos", len(day), "arenas", len(night), "arenas da noite", total, "triângulos")
    return T


def split_chunks(ob):
    """A cidade em blocos de uma grelha GRIDxGRID pelo centro de cada face."""
    me = ob.data
    centers = np.zeros(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("center", centers)
    centers = centers.reshape(-1, 3)
    size = 2 * L.HALF / GRID
    gi = np.clip(((centers[:, 0] + L.HALF) / size).astype(int), 0, GRID - 1)
    gj = np.clip(((centers[:, 1] + L.HALF) / size).astype(int), 0, GRID - 1)
    cell = gj * GRID + gi
    out = []
    for c in range(GRID * GRID):
        if not (cell == c).any():
            continue
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        kill = [f for f in bm.faces if cell[f.index] != c]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        nm = bpy.data.meshes.new("bloco_%02d" % c)
        bm.to_mesh(nm)
        bm.free()
        nm.color_attributes.active_color_name = "luz"
        clean(nm)
        no = bpy.data.objects.new("bloco_%02d" % c, nm)
        bpy.context.scene.collection.objects.link(no)
        out.append(no)
    bpy.data.objects.remove(ob)
    return out


def export(objs, path):
    # Só a camada da luz vai no ficheiro: o exportador escreve todas as camadas de cor, e o
    # jogo lê a primeira (era a cor sem luz das peças). Sem normais: o jogo desenha tudo sem
    # luz (e as janelas vêem a parede pela derivada).
    for ob in objs:
        me = ob.data
        # Pelo nome, uma a uma: ao apagar uma camada as referências das outras deslizam, e a
        # última apagava a das UV (a cidade ficava sem janelas).
        for name in [a.name for a in me.color_attributes if a.name != "luz"]:
            me.color_attributes.remove(me.color_attributes[name])
        if me.color_attributes.get("luz") is not None:
            me.color_attributes.active_color_name = "luz"
            me.color_attributes.render_color_index = me.color_attributes.active_color_index
    select_only(objs)
    bpy.ops.export_scene.gltf(filepath=str(path), export_yup=True, export_materials="NONE", export_apply=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=True, export_normals=False,
                              use_selection=True)


# --------------------------------------------------------------------------------------
# Os rivais e as instâncias: cozidos num estúdio (lado a lado, longe uns dos outros)
# --------------------------------------------------------------------------------------
def studio_bake(V, objs, samples, path):
    for k, ob in enumerate(objs):
        ob.location = ((k % 12) * SPACING, (k // 12) * SPACING, 0.0)
    ground = bpy.data.meshes.new("chao")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=400)
    bm.to_mesh(ground)
    bm.free()
    g = bpy.data.objects.new("chao", ground)
    bpy.context.scene.collection.objects.link(g)
    gm = bpy.data.materials.new("chao")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.36, 0.28, 1)
    ground.materials.append(gm)
    prepare_bake(objs)
    bw.bake(objs, samples)
    finish_colors(objs)
    to_point(objs)
    bpy.data.objects.remove(g)
    for ob in objs:
        ob.location = (0.0, 0.0, 0.0)
    export(objs, path)


def build_robots(V, samples, new=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    V._MATS.clear()
    V._ROBOT_DATA.clear()
    V.setup_light()
    skins = sorted({int(p.stem.split("_")[0]) for p in (V.QA / "robos").glob("*_novo.glb" if new else "*[0-9].glb")})
    objs = []
    for skin in skins:
        me = V.robot_mesh("%d_novo" % skin if new else skin)
        if me is None:
            continue
        ob = bpy.data.objects.new("robo_%d%s" % (skin, "_novo" if new else ""), me)
        bpy.context.scene.collection.objects.link(ob)
        # Virado para sul (a câmara do mapa olha para norte): +Z no Godot.
        me.transform(Matrix.Rotation(math.pi, 4, "Z"))
        decimate(ob, NEW_ROBOT_TRIS if new else ROBOT_TRIS)
        objs.append(ob)
    studio_bake(V, objs, samples, OUT / ("robos_novos.glb" if new else "robos.glb"))
    V.log("ROBÔS", len(objs), sum(tris(o) for o in objs), "triângulos")
    return skins


def mesh_object(name, me):
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def remesh(ob, voxel):
    """Uma só casca lisa (Remesh em voxels): os tufos e os rolos sobrepostos fundem-se e as faces
    de dentro desaparecem."""
    mod = ob.modifiers.new("Remesh", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = voxel
    mod.adaptivity = 0.0
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)


def part_faces(me, keep):
    """Uma malha nova só com as faces cujo índice de material passa em keep (os mesmos materiais)."""
    bm = bmesh.new()
    bm.from_mesh(me)
    kill = [f for f in bm.faces if not keep(f.material_index)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    out = bpy.data.meshes.new(me.name + "_parte")
    bm.to_mesh(out)
    bm.free()
    for m in me.materials:
        out.materials.append(m)
    return out


def role_of(mat):
    # Os materiais das peças chamam-se p_<papel>_<cor> (voltara_mapa._role_mat).
    parts = mat.name.split("_") if mat is not None else []
    return parts[1] if len(parts) >= 3 else ""


def round_tree(name, me, target):
    """A árvore como no render: a copa numa só casca redonda (sem os picos que o Decimate tirava
    dos tufos), simplificada para caber em `target` triângulos com o tronco. Os dois tons das
    folhas voltam à casca pelo tufo original mais perto."""
    crown_slots = {i for i, m in enumerate(me.materials) if role_of(m) in CROWN_ROLES}
    if not crown_slots:
        ob = mesh_object(name, me)
        decimate(ob, target)
        return ob
    crown_me = part_faces(me, lambda i: i in crown_slots)
    rest_me = part_faces(me, lambda i: i not in crown_slots)
    kd = KDTree(len(crown_me.polygons))
    tones = []
    for k, poly in enumerate(crown_me.polygons):
        kd.insert(poly.center, k)
        tones.append(poly.material_index)
    kd.balance()
    crown = mesh_object(name + "_copa", crown_me)
    rest = mesh_object(name + "_tronco", rest_me)
    remesh(crown, max(crown.dimensions) * CROWN_VOXEL)
    if len(rest_me.polygons):
        decimate(rest, max(12, int(target * 0.18)))
    decimate(crown, max(24, target - tris(rest)))
    for poly in crown.data.polygons:
        poly.material_index = tones[kd.find(poly.center)[1]]
    crown.data.polygons.foreach_set("use_smooth", np.ones(len(crown.data.polygons), bool))
    out = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bm.from_mesh(crown.data)
    bm.from_mesh(rest.data)
    bm.to_mesh(out)
    bm.free()
    for m in me.materials:
        out.materials.append(m)
    for o in (crown, rest):
        data = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(data)
    bpy.data.meshes.remove(me)
    return mesh_object(name, out)


def build_instances(V, samples):
    import nature_parts as nat
    bpy.ops.wm.read_factory_settings(use_empty=True)
    V._MATS.clear()
    V._ROLE_MATS.clear()
    V.setup_light()
    objs = []

    def add(name, me, target):
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        decimate(ob, target)
        objs.append(ob)

    def add_tree(name, make, kind):
        # Dois níveis: de longe (leve) e _perto (a copa com mais forma).
        lo, hi = TREE_LOD[kind]
        for suffix, target in (("", lo), ("_perto", hi)):
            objs.append(round_tree(name + suffix, make(), target))
    for i in range(4):
        add_tree("arvore_%d" % i, lambda s=i: V.part_object("arvore_%d" % s, lambda p: nat.broadleaf(p, 51 + s * 13, 1.1 + s * 0.2), V.TREE_PAL, 3.0), "arvore")
        add_tree("pinheiro_%d" % i, lambda s=i: V.part_object("pinheiro_%d" % s, lambda p: nat.conifer(p, 3 + s, 1.2 + s * 0.25), V.PINE_PAL, 3.2), "pinheiro")
    for i in range(2):
        add_tree("arbusto_%d" % i, lambda s=i: V.part_object("arbusto_%d" % s, lambda p: nat.shrub(p, 71 + s * 5, 1.0 + s * 0.3), V.TREE_PAL, 2.2), "arbusto")
    add("palmeira_0", V.palm_proto(), TREE_LOD["palmeira"][0])
    add("palmeira_0_perto", V.palm_proto(), TREE_LOD["palmeira"][1])
    for k, c in enumerate(V.CAR_COLORS):
        add("carro_%d" % k, V.car_proto(c), 200)
    add("carro_%d" % len(V.CAR_COLORS), V.car_proto("f2c14e", "autocarro"), 200)
    add("candeeiro_0", V.lamp_proto(), 100)
    summary = " ".join("%s=%d" % (o.name, tris(o)) for o in objs if not o.name.startswith(("carro", "candeeiro")))
    studio_bake(V, objs, samples, OUT / "instancias.glb")
    # As nuvens vão sem luz cozida: o jogo desenha-as com o seu shader (opacidade com o zoom).
    bpy.ops.wm.read_factory_settings(use_empty=True)
    V._MATS.clear()
    V._ROLE_MATS.clear()
    clouds = []
    for i in range(4):
        me = V.part_object("nuvem_%d" % i, lambda p, s=i: nat.cumulus(p, 61 + s * 7, 1.0 + s * 0.3), {"cloud": "f4f6f9"}, 1.0)
        ob = mesh_object("nuvem_%d" % i, me)
        # Uma só casca (os rolos sobrepostos fundidos: com transparência, as faces de dentro
        # viam-se) e lisa, com as normais suaves no ficheiro (a borda macia do shader).
        remesh(ob, max(ob.dimensions) * CLOUD_VOXEL)
        decimate(ob, CLOUD_TRIS)
        ob.data.polygons.foreach_set("use_smooth", np.ones(len(ob.data.polygons), bool))
        clouds.append(ob)
    select_only(clouds)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "nuvens.glb"), export_yup=True, export_materials="NONE",
                              export_apply=True, export_vertex_color="NONE", export_texcoords=False, use_selection=True)
    V.log("INSTÂNCIAS", len(objs), summary)
    V.log("NUVENS", len(clouds), [tris(o) for o in clouds])


# --------------------------------------------------------------------------------------
# Os sítios
# --------------------------------------------------------------------------------------
def rival_rings():
    """As posições dos rivais das missões e dos extra, em roda na praça (como build_robots)."""
    out = {}
    groups = {}
    for skin, band in L.CITY_RIVALS.items():
        groups.setdefault(L.BAND_PLACE[band], []).append(skin)
    for skin, place in L.FILLER_RIVALS.items():
        groups.setdefault(place, []).append(skin)
    for place, skins in groups.items():
        cx, cy = L.place(place)
        n = len(skins)
        for k, skin in enumerate(skins):
            ang = math.pi * (0.15 + 0.7 * (k + 0.5) / n) + math.pi
            rr = max(10 + 2.2 * n, {"Estufa": 24, "Observatório": 14, "Praça do Sol": 14}.get(place, 0))
            out[skin] = (cx + rr * math.cos(ang) * 1.1, cy + rr * math.sin(ang) * 0.7 + 4)
    return out


def write_json(V, T, scatter):
    arenas = {}
    for a in L.ARENAS:
        z = V.arena_z(T, a)
        entry = {"nome": a["nome"], "pos": gd(a["x"], a["y"], z), "noite": a["noite"] != a["peca"],
                 "espaco": a["z"] == "espaco", "jogavel": "boss" in a, "rot": a["rot"], "escala": a["escala"],
                 # O mundo do jogo original de que é a arena: é por ele que o mapa lhe pinta o chão.
                 "mundo": "" if a["z"] == "espaco" else {"art:jardim": "jardim"}.get(a["peca"], a["peca"] if a["peca"] in ("cidade", "oceano", "terra", "orbita", "aurora") else "")}
        slots = []
        if "boss" in a:
            if a["z"] == "espaco":
                x, y = a["x"] + 16, a["y"] + 20
                slots.append(gd(x, y, float(T.H(x, y))))
            else:
                bosses = [a["boss"]] + ([a["boss2"]] if "boss2" in a else [])
                c, s = math.cos(math.radians(a["rot"])), math.sin(math.radians(a["rot"]))
                for k in range(len(bosses)):
                    off = (k - (len(bosses) - 1) / 2) * 9
                    slots.append(gd(a["x"] + off * c, a["y"] + off * s, z + 0.6 * a["escala"]))
            entry["chefes"] = [a["boss"]] + ([a["boss2"]] if "boss2" in a else [])
            entry["dificeis"] = [a["hard"]] + ([a["hard2"]] if "hard2" in a else [])
        if not slots:
            slots.append(gd(a["x"], a["y"], z + 0.6 * a["escala"]))
        entry["lugares"] = slots
        arenas[a["id"]] = entry
    rivals = {str(k): gd(x, y, float(T.H(x, y))) for k, (x, y) in rival_rings().items()}
    bands = {band: gd(*L.place(place), float(T.H(*L.place(place)))) for band, place in L.BAND_PLACE.items()}
    for band, place in (("eclipse", "Posto Eclipse"), ("gancho", "Porto")):
        x, y = L.place(place)
        bands[band] = gd(x, y, float(T.H(x, y)))
    friends = {}
    for table, key in ((L.CAST, "dia"), (L.CAST_NIGHT, "noite")):
        for skin, place in table.items():
            cx, cy = L.place(place)
            x, y = cx + 4, cy - 14
            friends.setdefault(key, {})[str(skin)] = gd(x, y, float(T.H(x, y)))
    places = [{"nome": n, "pos": gd(x, y, float(T.H(x, y))), "texto": d} for n, x, y, d in L.PLACES]
    regions = [("MAR", 0, -470), ("PRAIA DE VOLTARA", -40, -188), ("BAIXA", 60, 150), ("BAIRRO ALTO", -125, 128),
               ("CAMPOS", -470, -20), ("FLORESTA", -470, 300), ("SERRA", -260, 520), ("ANOMALIA", 165, 560),
               ("ZONA INDUSTRIAL", 330, 95), ("DOCAS", 470, -150), ("RIO VOLTA", -300, 0)]
    inst = {}
    for kind, items in scatter.items():
        inst[kind] = [gd(x, y, z) + [round(float(rot), 3), round(float(esc), 3), int(var)] for x, y, z, rot, esc, var in items]
    # A altura do chão numa grelha de 20 m (para a câmara do jogo não entrar na serra):
    # linha j = norte do Blender (-600 + 20j), coluna i = leste (-600 + 20i).
    step = 20.0
    n = int(2 * L.HALF / step) + 1
    gx, gy = np.meshgrid(np.linspace(-L.HALF, L.HALF, n), np.linspace(-L.HALF, L.HALF, n))
    heights = np.round(np.maximum(T.H(gx, gy), 0.0), 1).reshape(-1).tolist()
    data = {"meia": L.HALF, "alturas": {"n": n, "passo": step, "h": heights}, "arenas": arenas, "rivais": rivals, "bandos": bands, "amigos": friends,
            "lugares": places, "regioes": [{"nome": n, "pos": gd(x, y, float(T.H(x, y)))} for n, x, y in regions],
            "porto_espacial": [{"arena": aid, "pos": gd(x, y, float(T.H(x, y)))} for aid, x, y in L.SPACEPORT["rampas"]],
            "instancias": inst}
    (OUT / "mapa.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    V.log("JSON", len(arenas), "arenas", len(rivals), "rivais", sum(len(v) for v in inst.values()), "instâncias")


def run(V, samples=32, only=None):
    random.seed(1)
    if only == "instancias":
        # Só as árvores, os carros, os candeeiros e as nuvens (o mapa.json não muda).
        build_instances(V, samples)
        return
    if only == "robos_novos":
        build_robots(V, samples, True)
        return
    if only == "mundo":
        # Só o mundo à volta da ilha (a borda vem do mapa.glb que já está feito).
        voltara_mundo.build(V, None, V.log)
        return
    T = build_map(V, samples)
    scatter = {k: list(v) for k, v in V.SCATTER.items()}
    write_json(V, T, scatter)
    if only == "cidade":
        # A cidade e o mundo à volta, sem refazer os robôs nem os protótipos das árvores.
        voltara_mundo.build(V, getattr(V, "LUZ_TERRENO", None), V.log)
        return
    build_robots(V, samples)
    build_instances(V, samples)
    voltara_mundo.build(V, getattr(V, "LUZ_TERRENO", None), V.log)
