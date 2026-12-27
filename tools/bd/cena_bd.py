"""Monta e fotografa os quadros da BD: robôs em pose, câmara, três luzes lidas à parte e as passagens para a tinta.

    python3 cena_bd.py <módulo de quadros> <quadro> [quadro...] [--rapido]

Um quadro é uma função do módulo que recebe a Cena, põe os robôs em pose e escolhe a câmara. Sai um EXR com cor, luz,
normais, distância, objeto, material e as coordenadas do ecrã da cara, mais um .json com o que a tinta precisa.
Coordenadas do Godot: Y para cima, frente dos robôs em -Z, a direita deles em +X.
"""
import importlib
import json
import math
import os
import sys
import time
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))
import robos_bd as rb  # noqa: E402  (também põe os modelos do jogo no caminho)
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import robot_kit as rk  # noqa: E402
from mech_kit import sub  # noqa: E402

from casa import CASA  # noqa: E402
C, Ci = rk.CONVERT, rk.CONVERT.inverted()
V = Vector

# Mãos: (dedos: três juntas cada um, polegar, quanto o polegar se fecha). Uma dobra por dedo quando a lista é dupla.
MAOS = {
    "solta": ((14, 24, 16), (14, 20), 0.0),
    "aberta": ((3, 6, 5), (4, 6), 0.0),
    "stop": ((-4, 2, 2), (2, 4), 0.0),
    "punho": ((84, 96, 62), (4, 8), 1.0),
    "guiador": ((62, 78, 44), (10, 18), 0.75),
    "segura": ((30, 46, 30), (18, 26), 0.35),
    "aponta": (((4, 6, 4), (80, 92, 60), (84, 94, 60), (86, 94, 60)), (10, 20), 0.85),
    "toca": (((8, 14, 10), (46, 60, 40), (62, 74, 46), (70, 78, 46)), (16, 24), 0.45),
    "polegar": ((84, 96, 62), (0, 0), -0.6),
}


def mao_matrizes(H, pose):
    """As peças da mão no referencial `H` do pulso, com dobras por dedo."""
    dobras, polegar, fecho = pose
    if not isinstance(dobras[0], (tuple, list)):
        dobras = [dobras] * 4
    lerp = br.lerp
    palma = sub(H, 0, -0.056, 0)
    out = {"palma": H}
    abre = 1.0 - max(0.0, min(1.0, dobras[1][0] / 60.0))
    for i, comp in enumerate(br.DIGITS):
        cur = sub(palma, 0.001, -0.040 + (0.003 if i == 3 else 0.0), -0.0318 + i * 0.0212, rot=((i - 1.5) * -4.0 * abre, 0, 0))
        for k, c in enumerate(comp):
            cur = sub(cur, rot=(0, 0, -(dobras[i][k] + (i * 3 if fecho < 0.5 else 0))))
            out[f"dedo{i}{k}"] = cur
            cur = sub(cur, 0, -c, 0)
    t = fecho
    base = sub(palma, lerp(-0.006, -0.0285, max(t, 0.0)), 0.014, lerp(-0.040, -0.0345, max(t, 0.0)), rot=(lerp(-36, -86, t), 0, lerp(-22, 0, t)))
    out["polegar0"] = base
    cur = sub(base, 0, -0.030, 0)
    for k, c in enumerate(br.THUMB):
        cur = sub(cur, rot=(0, 0, -polegar[k]))
        out[f"polegar{k + 1}"] = cur
        cur = sub(cur, 0, -c, 0)
    return out


class _Elite:
    """O BIT DE ELITE é o estudante com peças por cima: o que bit_elite não diz, diz bit_estudante."""

    def __getattr__(self, nome):
        for m in ("bit_elite", "bit_estudante"):
            m = importlib.import_module(m)
            if hasattr(m, nome):
                return getattr(m, nome)
        raise AttributeError(nome)


def _modulo(nome):
    return _Elite() if nome == "elite" else importlib.import_module({"bit": "bit_estudante"}.get(nome, nome + "_novo"))


class Robo:
    """Um robô em cena. Tudo o que se pede à pose é em metros e graus, no referencial do próprio robô (frente em -Z)."""

    def __init__(self, cena, nome):
        self.cena, self.nome, self.mod = cena, nome, _modulo(nome)
        antes = set(bpy.data.objects)
        with bpy.data.libraries.load(str(CASA / "robos" / f"{nome}.blend")) as (de, para):
            para.objects = de.objects
        self.objs = []
        for ob in para.objects:
            bpy.context.collection.objects.link(ob)
            for k, v in (("shadow_terminator_shading_offset", 0.18), ("shadow_terminator_geometry_offset", 0.12)):
                if hasattr(ob, k):
                    setattr(ob, k, v)
            if ob.type == "ARMATURE":
                self.arm = ob
            else:
                self.objs.append(ob)
        self.pose_args = {}
        self.maos = {}
        self.arma = 0.0
        self.tamanho, self.pose_baixa, self.arma_feita = 1.0, False, False
        assert antes is not None

    def pecas(self, *prefixos):
        return [o for o in self.objs if o["peca"].startswith(prefixos)]

    def mostra(self, ver, *prefixos):
        for o in self.pecas(*prefixos):
            o.hide_render = not ver

    def pose(self, onde=(0, 0, 0), vira=0.0, inclina=(0, 0, 0), bacia=(0, 0, 0), bacia_rot=(0, 0, 0), tronco=(0, 0, 0), pescoco=(0, 0, 0),
             cabeca=(0, 0, 0), pe_d=None, pe_e=None, mao_d=None, mao_e=None, dedos_d="solta", dedos_e="solta", joelhos=(0.25, 0.25), arma=0.0):
        """`vira`: graus à volta de Y do robô todo; `inclina`: do corpo todo (x, y, z); `bacia`: deslocação das ancas;
        rotações em graus (x: negativo inclina para a frente; y: positivo vira para a esquerda dele; z: positivo tomba para a
        esquerda dele). Pés: (x, y, z do tornozelo, guinada[, bico para baixo]). Mãos: dict com `pulso` (x, y, z), `palma` (para onde
        a palma olha), `dedos` (para onde os dedos apontam) e `cotovelo` (para onde o cotovelo foge)."""
        m, arm = self.mod, self.arm
        arm.location, arm.rotation_euler = (0, 0, 0), (0, 0, 0)
        eixos = lambda r: [((1, 0, 0), r[0]), ((0, 1, 0), r[1]), ((0, 0, 1), r[2])]
        rots = {"bacia": eixos(bacia_rot), "peito": eixos(tronco), "pescoco": eixos(pescoco), "cabeca": eixos(cabeca)}
        off = V(bacia)
        posed = bn.pose(arm, rots, offset=off)
        aims, rolos = {}, {}
        H, K, A = V(m.HIP), V(m.KNEE), V(m.ANKLE)
        for lado, sfx, pe, abre in ((1, ".R", pe_d, joelhos[0]), (-1, ".L", pe_e, joelhos[1])):
            if pe is None:
                pe = (lado * A.x, A.y, A.z, -lado * 9.0)
            anca = bn.b2g(posed["coxa" + sfx].translation)
            torn, guin = V(pe[:3]), math.radians(pe[3])
            bico = math.radians(pe[4]) if len(pe) > 4 else 0.0
            frente = V((-math.sin(guin), 0, -math.cos(guin)))
            joelho = bn.two_bone(anca, torn, (H - K).length, (K - A).length, frente + V((lado * abre, 0, 0)))
            aims["coxa" + sfx], aims["canela" + sfx] = joelho - anca, torn - joelho
            descanso = bn.b2g(arm.data.bones["pe" + sfx].tail_local - arm.data.bones["pe" + sfx].head_local)
            desce = math.atan2(-descanso.y, math.hypot(descanso.x, descanso.z))
            aims["pe" + sfx] = frente * math.cos(desce + bico) + V((0, -math.sin(desce + bico), 0))
            aims["dedos" + sfx] = frente + V((0, -0.10 - math.tan(bico) * 0.5, 0))
        S, E, W = V(m.SHOULDER), V(m.ELBOW), V(m.WRIST)
        self._braco = {}
        for lado, sfx, mao in ((1, ".R", mao_d), (-1, ".L", mao_e)):
            ombro = bn.b2g(posed["braco" + sfx].translation)
            if mao is None:
                mao = {"pulso": tuple(ombro + V((lado * 0.13, -((S - E).length + (E - W).length) * 0.955, -0.05)))}
            pulso = V(mao["pulso"])
            alcance = ((S - E).length + (E - W).length) * 0.985
            if (pulso - ombro).length > alcance:
                pulso = ombro + (pulso - ombro).normalized() * alcance
            foge = V(mao.get("cotovelo", (lado * 0.6, -0.8, 0.5)))
            cot = bn.two_bone(ombro, pulso, (S - E).length, (E - W).length, foge)
            aims["braco" + sfx], aims["antebraco" + sfx] = cot - ombro, pulso - cot
            aims["mao" + sfx] = V(mao["dedos"]) if "dedos" in mao else pulso - cot
        posed = bn.pose(arm, rots, aims, offset=off)
        # As mãos rodam até a palma olhar para onde se pede; meio caminho dessa volta fica no antebraço.
        for lado, sfx, mao in ((1, ".R", mao_d), (-1, ".L", mao_e)):
            if not mao or "palma" not in mao:
                continue
            osso = "mao" + sfx
            b = arm.data.bones[osso]
            D = posed[osso] @ b.matrix_local.inverted()
            descanso = m.hand_frame(lado)
            palma = (Ci.to_3x3() @ (D.to_3x3() @ (C.to_3x3() @ (descanso.to_3x3() @ V((-1, 0, 0)))))).normalized()
            eixo = V(aims[osso]).normalized()
            quer = V(mao["palma"])
            quer = (quer - eixo * quer.dot(eixo)).normalized()
            tem = (palma - eixo * palma.dot(eixo)).normalized()
            ang = math.degrees(math.atan2(eixo.dot(tem.cross(quer)), tem.dot(quer)))
            rolos[osso] = ang
            if "dedos" not in mao:
                rolos["antebraco" + sfx] = ang * 0.35
                rolos[osso] = ang
        if rolos:
            bn.pose(arm, rots, aims, offset=off, rolls=rolos)
        self.dedos(dedos_d, ".R")
        self.dedos(dedos_e, ".L")
        self.arma_feita = arma > 0.9
        if arma > 0:
            br.apply_motion(self.objs, m.arm_motion(arma), ".R")
            for ob in self.objs:
                for nome, t in getattr(m, "SHOW", {}).items():
                    if ob["peca"].startswith(nome):
                        ob.hide_render = arma < t
                for nome, t in getattr(m, "HIDE", {}).items():
                    if ob["peca"].startswith(nome) and ob["peca"].endswith(".R") and not ob["peca"].startswith("dedos"):
                        ob.hide_render = arma >= t
        self.coloca(onde, vira, inclina)
        return self

    def em_acao(self, onde=(0, 0, 0), vira=0.0, tamanho=1.0):
        """A pose de ação já aprovada do próprio modelo (a função `acao` dele), sem o render."""
        import robo_novo_cena as rc
        guarda = (rc.scene, br.stage, bn.aim, bn.shot, bn.pose)
        chamadas = []
        real = bn.pose
        rc.scene = lambda *_a, **_k: (self.objs, self.arm, {})
        br.stage = lambda *_a, **_k: None
        bn.aim = lambda *_a, **_k: None
        bn.shot = lambda *_a, **_k: None
        bn.pose = lambda arm, *a, **k: (chamadas.append(1), real(arm, *a, **k))[1]
        try:
            self.mod.acao("/tmp/nada")
        finally:
            rc.scene, br.stage, bn.aim, bn.shot, bn.pose = guarda
        self.coloca(onde, vira, tamanho=tamanho)
        return self

    def coloca(self, onde=(0, 0, 0), vira=0.0, inclina=(0, 0, 0), tamanho=1.0):
        arm = self.arm
        arm.location = bn.g2b(onde)
        r = Matrix.Rotation(math.radians(vira), 4, "Y")
        for eixo, g in zip("XYZ", inclina):
            r = r @ Matrix.Rotation(math.radians(g), 4, eixo)
        arm.rotation_mode = "QUATERNION"
        arm.rotation_quaternion = (C @ r @ Ci).to_quaternion()
        arm.scale = (tamanho,) * 3
        bpy.context.view_layer.update()

    def dedos(self, pose, sfx):
        if pose is None:
            return
        lado = 1 if sfx == ".R" else -1
        pose = MAOS[pose] if isinstance(pose, str) else pose
        H = self.mod.hand_frame(lado)
        try:
            descanso = self.mod.hand_rest(lado, "solta")
        except TypeError:
            descanso = self.mod.hand_rest(lado)
        except AttributeError:
            descanso = br.hand_matrices(H, br.HAND["solta"])
        if self.nome == "batida" and lado < 0:                # foi feita com a mão da prancheta
            descanso = self.mod.hand_rest(lado, "prancha")
        agora = mao_matrizes(H, pose)
        br.apply_motion(self.objs, {n: agora[n] @ descanso[n].inverted() for n in agora if n in descanso}, sfx)

    def mundo(self, p):
        """Um ponto do referencial do robô (em repouso) em coordenadas da cena."""
        return Ci @ (self.arm.matrix_world @ (C @ V((*p, 1)).to_3d()))

    def mao(self, sfx):
        """O referencial da mão em cena: -Y para os dedos, -X para onde a palma olha, -Z para o polegar."""
        lado = 1 if sfx == ".R" else -1
        try:
            desc = self.mod.hand_rest(lado, "solta")
        except TypeError:
            desc = self.mod.hand_rest(lado)
        except AttributeError:
            desc = br.hand_matrices(self.mod.hand_frame(lado), br.HAND["solta"])
        if self.nome == "batida" and lado < 0:
            desc = self.mod.hand_rest(lado, "prancha")
        ob = (self.pecas("palma" + sfx) or self.pecas("meia0" + sfx))[0]     # (a palma direita da BATIDA abre-se em duas)
        m = Ci @ ob.matrix_world @ C @ desc["palma"]
        eixos = [m.to_3x3() @ V(e) for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]
        r = Matrix([e.normalized() for e in eixos]).transposed().to_4x4()
        r.translation = m.translation
        return r

    def osso(self, nome, ponta=False):
        pb = self.arm.pose.bones[nome]
        return bn.b2g(self.arm.matrix_world @ (pb.tail if ponta else pb.head))


class Cena:
    def __init__(self, largura, altura, rapido=False):
        rb.limpa()
        self.w, self.h, self.rapido = largura, altura, rapido
        self.robos, self.info = {}, {"caras": {}}
        r = bpy.context.scene.render
        r.resolution_x, r.resolution_y, r.resolution_percentage = largura, altura, 100
        self.camara = None

    def robo(self, nome):
        r = Robo(self, nome)
        self.robos[nome] = r
        return r

    def mota(self, onde=(0, 0, 0), vira=0.0, inclina=(0, 0, 0)):
        with bpy.data.libraries.load(str(CASA / "robos" / "mota.blend")) as (de, para):
            para.objects = de.objects
        raiz = None
        for ob in para.objects:
            bpy.context.collection.objects.link(ob)
            if ob.type == "EMPTY":
                raiz = ob
        self.assenta(raiz, onde, vira, inclina)
        return raiz

    @staticmethod
    def matriz(onde, vira, inclina):
        r = Matrix.Rotation(math.radians(vira), 4, "Y")
        for eixo, g in zip("XYZ", inclina):
            r = r @ Matrix.Rotation(math.radians(g), 4, eixo)
        return Matrix.Translation(V(onde)) @ r

    def assenta(self, ob, onde, vira=0.0, inclina=(0, 0, 0)):
        ob.matrix_world = C @ self.matriz(onde, vira, inclina) @ Ci
        bpy.context.view_layer.update()

    def na_mao(self, raiz, robo, sfx, desloca=(0, 0, 0), roda=(0, 0, 0)):
        """Prende um adereço à mão: `desloca` e `roda` no referencial da mão."""
        m = robo.mao(sfx) @ Matrix.Translation(V(desloca))
        for eixo, g in zip("XYZ", roda):
            m = m @ Matrix.Rotation(math.radians(g), 4, eixo)
        raiz.matrix_world = C @ m @ Ci
        bpy.context.view_layer.update()
        return m

    def adereco(self, nome, constroi, cores, robo="adereco"):
        """Uma peça solta (telemóvel, terminal, tijolo): `constroi(part)` faz a geometria à volta da origem."""
        model = bn.Model()
        constroi(model.part(nome, None))
        raiz = bpy.data.objects.new(nome, None)
        bpy.context.collection.objects.link(raiz)
        for ob in bn.make_objects(model, rb.paleta(robo, cores)):
            ob.parent = raiz
            ob["peca"], ob["robo"] = nome, robo
            ob.pass_index = rb.ROBOS[robo] + 8 * (len(self.robos) + 1)
        return raiz

    def chao(self, y=0.0, lado=60.0):
        bpy.ops.mesh.primitive_plane_add(size=lado, location=(0, 0, y))
        ob = bpy.context.active_object
        ob.name = "chao"
        ob.data.materials.append(rb.material("chao", "chao", "808080", 0))
        ob.pass_index = 200
        return ob

    def luz(self, de, canal, forca=1.0, macia=0.6):
        """Um sol vindo da direção `de`; `canal` 0 = principal, 1 = recorte, 2 = enchimento (lidos em R, G e B)."""
        d = bpy.data.lights.new("sol", "SUN")
        d.energy = math.pi * forca
        d.angle = math.radians(macia)
        d.color = [1.0 if k == canal else 0.0 for k in range(3)]
        ob = bpy.data.objects.new("sol", d)
        bpy.context.collection.objects.link(ob)
        ob.rotation_euler = bn.g2b(V(de)).to_track_quat("Z", "Y").to_euler()
        if canal == 0:
            self.info["sol"] = list(V(de).normalized())
        return ob

    def olha(self, olho, alvo, lente=50.0, rola=0.0):
        """Câmara em `olho` a olhar para `alvo` (lente em mm, sensor de 36 mm na largura)."""
        cam = bpy.data.objects.new("camara", bpy.data.cameras.new("camara"))
        bpy.context.collection.objects.link(cam)
        cam.data.lens, cam.data.sensor_fit, cam.data.sensor_width = lente, "HORIZONTAL", 36.0
        cam.data.clip_start, cam.data.clip_end = 0.02, 300.0
        o, a = V(olho), V(alvo)
        bn.aim(cam, a, o - a, dist=(o - a).length, roll=rola)
        bpy.context.scene.camera = cam
        self.camara = cam
        bpy.context.view_layer.update()
        frente = (a - o).normalized()
        # Onde cai a linha do horizonte, em fração da altura a contar de cima.
        meia = 18.0 / lente * self.h / self.w
        self.info["olho"], self.info["lente"] = list(o), lente
        self.info["horizonte"] = 0.5 + math.tan(math.asin(max(-1, min(1, frente.y)))) / (2 * meia)
        return cam

    def no_ecra(self, p):
        """Onde cai um ponto da cena no quadro (0..1, a contar da esquerda e de cima)."""
        from bpy_extras.object_utils import world_to_camera_view
        q = world_to_camera_view(bpy.context.scene, self.camara, bn.g2b(V(p)))
        return [q.x, 1.0 - q.y]

    def dispara(self, nome, amostras=14):
        sc = bpy.context.scene
        esc = 1.0 if self.rapido else 2.0
        bn.cycles(int(self.w * esc), int(self.h * esc), 8 if self.rapido else amostras, transparent=True)
        sc.render.threads_mode, sc.render.threads = "FIXED", int(os.environ.get("FIOS", 4))
        c = sc.cycles
        c.max_bounces = c.diffuse_bounces = c.glossy_bounces = c.transmission_bounces = 0
        c.use_adaptive_sampling = False
        c.pixel_filter_type = "BOX"
        c.filter_width = 1.0
        mundo = bpy.data.worlds.new("mundo")
        mundo.use_nodes = True
        mundo.node_tree.nodes["Background"].inputs[1].default_value = 0.0
        mundo.light_settings.distance = 0.30
        sc.world = mundo
        vl = sc.view_layers[0]
        for p in ("use_pass_diffuse_direct", "use_pass_normal", "use_pass_z", "use_pass_object_index", "use_pass_material_index", "use_pass_uv", "use_pass_ambient_occlusion"):
            setattr(vl, p, True)
        im = sc.render.image_settings
        if hasattr(im, "media_type"):
            im.media_type = "MULTI_LAYER_IMAGE"
        im.file_format = "OPEN_EXR_MULTILAYER"
        im.color_depth, im.exr_codec = "32", "ZIP"
        saida = CASA / "exr"
        saida.mkdir(exist_ok=True)
        t = time.time()
        sc.render.filepath = str(saida / f"{nome}.exr")
        bpy.ops.render.render(write_still=True)
        self.info.update(w=self.w, h=self.h, escala=esc)
        cam = self.camara.matrix_world.to_3x3()
        self.info["cores"] = {str(m.pass_index): m["cor"] for m in bpy.data.materials if "cor" in m}
        self.info["camara"] = [list(bn.b2g(cam @ V(e))) for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]
        (saida / f"{nome}.json").write_text(json.dumps(self.info))
        print("QUADRO", nome, "%.0fs" % (time.time() - t), flush=True)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    rapido = "--rapido" in sys.argv
    q = importlib.import_module(args[0])
    for nome in args[1:]:
        f = getattr(q, nome)
        cena = Cena(*f.tamanho, rapido=rapido)
        cena.nome = nome
        f(cena)
        chave = nome.replace(".", "-") if "." in nome else f"{args[0]}-{nome}"
        if "--so-pontos" in sys.argv:                       # volta a medir os pontos no ecrã sem fotografar outra vez
            j = CASA / "exr" / f"{chave}.json"
            velho = json.loads(j.read_text())
            velho.update({k: v for k, v in cena.info.items() if k in ("jatos", "discos", "pontos", "bolha")})
            j.write_text(json.dumps(velho))
            print("PONTOS", chave)
            continue
        cena.dispara(chave)


if __name__ == "__main__":
    main()
