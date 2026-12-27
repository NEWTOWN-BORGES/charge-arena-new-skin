"""Os robôs do jogo prontos a posar para a BD: materiais simples (cor chapada, luz lida à parte), esqueleto e mãos.

    python3 robos_bd.py bit batida mota ...      grava robos/<nome>.blend

Cada objeto leva pass_index do robô e o material leva o índice do papel de cor, para a tinta saber o que é o quê.
"""
import math
import os
import sys
from pathlib import Path

MODELOS = os.environ.get("MODELOS", str(Path(__file__).resolve().parents[1] / "blender"))
AQUI = Path(__file__).resolve().parent
sys.path.insert(0, MODELOS)
sys.path.insert(0, str(AQUI))
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import robot_kit as rk  # noqa: E402

from casa import CASA  # noqa: E402
# O número de cada papel de cor (o índice do material é robô * 32 + papel).
PAPEIS = ["nada", "shell", "trim", "dark", "metal", "rubber", "screen", "glow", "team", "hazard", "label", "rust", "ecra", "glass", "chao", "siren", "azul", "papel", "spark", "eye"]
ROBOS = {"bit": 1, "batida": 2, "agente": 3, "mota": 4, "adereco": 5, "broto": 6, "rosca": 7, "bigorna": 8, "salvo": 9, "gancho": 10, "orbita": 11,
         "faisca": 12, "magnus": 13, "helio": 14, "eclipse": 15, "voltz": 16, "elite": 17, "caixa": 18, "peca": 19, "mesa": 20}


def material(nome, papel, cor, robo):
    """Difuso liso com um pouco de brilho: a cor sai do índice, a luz sai da passagem difusa."""
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if papel == "glass" and robo == ROBOS["orbita"]:        # a bolha do capacete: só se desenha o reflexo, na tinta
        t = nt.nodes.new("ShaderNodeBsdfTransparent")
        nt.links.new(t.outputs[0], out.inputs["Surface"])
    elif papel in ("glow", "spark", "eye"):
        e = nt.nodes.new("ShaderNodeEmission")
        e.inputs["Color"].default_value = (*rk.hex_rgb(cor), 1)
        nt.links.new(e.outputs[0], out.inputs["Surface"])
    else:
        d = nt.nodes.new("ShaderNodeBsdfDiffuse")
        d.inputs["Color"].default_value = (*rk.hex_rgb(cor), 1)
        nt.links.new(d.outputs[0], out.inputs["Surface"])
    m.pass_index = robo * 32 + PAPEIS.index(papel)
    m["cor"] = cor
    return m


def paleta(robo, cores):
    mats = {}
    for papel, cor in cores.items():
        if papel in PAPEIS:
            mats[papel] = material(f"{robo}_{papel}", papel, cor, ROBOS[robo])
    mats["ecra"] = material(f"{robo}_ecra", "ecra", "05070a", ROBOS[robo])
    mats["face"] = mats["ecra"]
    mats.setdefault("glass", material(f"{robo}_glass", "glass", "17202a", ROBOS[robo]))
    return mats


def limpa():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def grava(nome):
    p = CASA / "robos"
    p.mkdir(exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(p / f"{nome}.blend"), compress=True)
    print("GRAVADO", nome, len(bpy.data.objects), "objetos", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"), "vertices")


def corpo(nome, mod, cara="ecra"):
    """`cara`: "ecra" deixa a expressão para a tinta; "face" traz os olhos feitos no modelo."""
    limpa()
    model = bn.Model()
    try:
        mod.build_body(model, cara)
    except TypeError:
        mod.build_body(model)
    mats = paleta(nome, mod.PALETTE)
    arm = bn.make_rig(mod.bones())
    arm.name = arm.data.name = nome
    objs = bn.make_objects(model, mats, arm)
    esconde = getattr(mod, "SHOW", {})
    for ob in objs:
        peca = ob.name.split("__")[0]
        ob["peca"], ob["robo"] = peca, nome
        ob.pass_index = ROBOS[nome]
        ob.hide_render = any(ob.name.startswith(k) for k in esconde)
    grava(nome)


def mota():
    import bit_estudante as be
    limpa()
    model = bn.Model()
    import mota_nova
    mota_nova.mota(model.part("mota", None))
    cores = dict(be.PALETTE, glass="22303c", siren="ff4a3a")
    objs = bn.make_objects(model, paleta("mota", cores))
    raiz = bpy.data.objects.new("mota", None)
    bpy.context.collection.objects.link(raiz)
    for ob in objs:
        ob.parent = raiz
        ob["peca"], ob["robo"] = "mota", "mota"
        ob.pass_index = ROBOS["mota"]
    grava("mota")


if __name__ == "__main__":
    for nome in sys.argv[1:]:
        if nome == "bit":
            import bit_estudante
            corpo("bit", bit_estudante)
        elif nome == "batida":
            import batida_novo
            corpo("batida", batida_novo)
        elif nome == "mota":
            mota()
        elif nome in ("agente", "voltz"):
            import importlib
            corpo(nome, importlib.import_module(nome + "_novo"))
        elif nome == "elite":
            import bit_elite
            corpo("elite", bit_elite)
        else:                                               # os outros trazem a cara do modelo
            import importlib
            corpo(nome, importlib.import_module(nome + "_novo"), "ecra" if nome == "broto" else "face")
