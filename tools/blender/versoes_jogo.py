"""As versões dos robôs novos no jogo (os corrompidos, o BIT DE ELITE e o ECLIPSE RUBRO): o mesmo cozinheiro do robô de
origem (<robô>_novo_jogo.py), corrido com o modelo já "vestido" pela versão, noutro ficheiro e com outro prefixo.

    python3 tools/blender/versoes_jogo.py <versão> [<versão>...]     (ou `tudo`)

Cada entrada de VERSIONS diz o módulo do modelo, o cozinheiro, o prefixo das peças, o ficheiro, as peças a mais (`parts`: uma
que já exista leva mais isso) e os nós a mais no rig (`nodes`): o que anda à roda ("spin"), o que flutua ("float") e o que
baloiça ("swing": o eixo, quantos radianos, o passo e a fase).
"""
import importlib
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import bpy  # noqa: E402,F401
from mathutils import Vector  # noqa: E402

import bit_novo_jogo as bj  # noqa: E402
import robo_novo_jogo as jogo  # noqa: E402
import robot_kit as kit  # noqa: E402

STILL = [[0.0, bj.ZERO, bj.IDENT]]


def loose(build, *args):
    return lambda p: build(jogo.Placed(p), *args)


def light(build, k):
    """A mesma peça com menos segmentos: os tentáculos têm dezenas de ventosas."""
    def lighter(p):
        was = kit.DETAIL
        kit.DETAIL = was * k
        build(p)
        kit.DETAIL = was
    return lighter


def node(entry, prefix, name, part, pivot, parent="Body", **how):
    entry["nodes"].append({"name": name, "part": prefix + part if part else "", "parent": parent, "pivot": bj.vec(Vector(pivot)), "keys": STILL, **how})


def turn(axis, speed):
    return [*bj.vec(Vector(axis).normalized()), speed]


# ---- o que cada uma tem a mais ----
def rosca_turbo(v):
    parts = {"torso": lambda p: [v.saw_arm(jogo.Placed(p), s) for s in (1, -1)], "fan": loose(v.blower), "saw0": loose(v.saw, 1), "saw1": loose(v.saw, -1)}

    def nodes(entry, prefix):
        node(entry, prefix, "RFan", "fan", v.ENGINE.translation, spin=turn(v.ENGINE.to_3x3() @ Vector((0, 1, 0)), 8.0))
        for i, s in enumerate((1, -1)):
            node(entry, prefix, f"RSaw{i}", f"saw{i}", v.mirror(v.SAW_D, s), spin=turn((1, 0, 0), -13.0))
    return parts, nodes


def salvo_blindado(v):
    """Os dentes do casulo da direita, que no jogo é um nó à parte."""
    return {"podlift": lambda p: v.jaws(v.base.Through(jogo.Placed(p), v.base.BODY), v.T(*v.POD))}, None


def orbita_dourada(v):
    parts = {"torso": loose(v.horizon), "hole": loose(v.hole)}
    return parts, lambda entry, prefix: node(entry, prefix, "RHole", "hole", v.HOLE, spin=turn(v.HOLE_M.to_3x3() @ Vector((0, 1, 0)), 0.55))


def gancho_negro_novo(v):
    v.APART = True
    arms = [(k, s) for k in range(len(v.KRAKEN)) for s in (1, -1)]
    parts = {"parrot": loose(v.parrot), **{f"kraken{i}": light(loose(v.arm_of_kraken, k, s), 0.55) for i, (k, s) in enumerate(arms)}}

    def nodes(entry, prefix):
        node(entry, prefix, "RParrot", "parrot", (-0.308, 1.176, -0.006), swing=[0.0, 1.0, 0.0, 0.22, 1.3, 0.0])
        for i, (k, s) in enumerate(arms):
            x, y, z = v.KRAKEN[k][0][0]
            node(entry, prefix, f"RKraken{i}", f"kraken{i}", (s * x, y, z), swing=[*bj.vec(Vector((0.35, 0.25 * s, s * 1.0)).normalized()), 0.085, 1.05 + 0.13 * k, 1.7 * i])
    return parts, nodes


def broto_selvagem(v):
    v.APART = True
    parts = {f"trap{k}": loose(v.flytrap, k) for k in range(len(v.TRAPS))}

    def nodes(entry, prefix):
        for k, (way, *_more) in enumerate(v.TRAPS):
            node(entry, prefix, f"RTrap{k}", f"trap{k}", way[0], swing=[*bj.vec(Vector((0.8, 0.0, 0.6 - 0.6 * k)).normalized()), 0.070, 1.5 + 0.35 * k, 2.1 * k])
    return parts, nodes


def broto_flor(v):
    """A transformação da LUTA: as flores do jarro, as folhas-asa, as fitas e a planta da cabeça baloiçam cada uma por si."""
    v.APART = True
    parts = {**{f"flower{k}": light(loose(v.big_flower, k), 0.62) for k in range(len(v.FLOWERS))},
             **{f"leafwing{i}": light(loose(v.wing, s), 0.8) for i, s in enumerate((1, -1))},
             **{f"ribbon{i}": light(loose(v.ribbon, s), 0.7) for i, s in enumerate((1, -1))}, "sprout": light(loose(v.crown_plant), 0.8)}

    def nodes(entry, prefix):
        for k, (way, *_more) in enumerate(v.FLOWERS):
            node(entry, prefix, f"RFlower{k}", f"flower{k}", way[0], swing=[*bj.vec(Vector((0.7, 0.0, 0.7 if k % 2 else -0.7)).normalized()), 0.075, 1.35 + 0.22 * k, 1.9 * k])
        for i, s in enumerate((1, -1)):
            node(entry, prefix, f"RLeafWing{i}", f"leafwing{i}", (0.05 * s, 0.905, 0.340), swing=[*bj.vec(Vector((0.25, 0.0, s)).normalized()), 0.095, 1.15, 0.5 + 0.4 * i])
            node(entry, prefix, f"RRibbon{i}", f"ribbon{i}", (0.07 * s, 0.800, 0.386), swing=[*bj.vec(Vector((1.0, 0.0, 0.5 * s)).normalized()), 0.150, 1.7, 1.3 * i])
        node(entry, prefix, "RSprout", "sprout", v.SPROUT[0], "Head", swing=[*bj.vec(Vector((0.6, 0.0, 0.8)).normalized()), 0.070, 1.6, 0.8])
    return parts, nodes


def faisca_celeste(v):
    """A transformação da LUTA: o anel roda devagar com os seus oito tambores, e as faixas do céu baloiçam cada uma por si."""
    v.APART = True
    parts = {f"sash{k}{i}": loose(v.sash, k, s) for k in range(len(v.SASHES)) for i, s in enumerate((1, -1))}
    for n, (k, side) in enumerate((k, side) for k in range(len(v.DRUMS)) for side in (1, -1)):
        parts[f"drum{n}"] = lambda p, k=k, side=side: [v.drum(v.Flat(jogo.Placed(p)), v.drum_frame(k, side)), v.lit(v.Flat(jogo.Placed(p)), k, side)]

    def nodes(entry, prefix):
        for one in entry["nodes"]:
            if one["name"] == "RStorm":
                one["float"] = [0.0, 1.0, 0.0, 0.07, *bj.vec(Vector((0, 0, 1))), 0.42]
        for k, (way, *_more) in enumerate(v.SASHES):
            for i, s in enumerate((1, -1)):
                x, y, z = way[0]
                node(entry, prefix, f"RSash{k}{i}", f"sash{k}{i}", (s * x, y, z), swing=[*bj.vec(Vector((1.0, 0.0, 0.45 * s)).normalized()), 0.115 - 0.02 * k, 1.25 + 0.35 * k, 1.4 * i + 0.7 * k])
    return parts, nodes


def gancho_mares(v):
    """A transformação da LUTA: a roda do leme nunca pára, as velas respiram, as abas, as plumas e o papagaio baloiçam e os peixes dão a volta à barriga."""
    parts = {"parrot": light(loose(v.parrot), 0.8), **{f"fish{k}": loose(v.fish, k) for k in range(len(v.SHOAL))},
             "plume": light(lambda p: v.plume(v.Through(jogo.Placed(p), v.HEAD)), 0.8)}
    for i, s in enumerate((1, -1)):
        parts[f"sail{i}"] = loose(v.sail, s)
        parts[f"tail{i}"] = light(loose(v.tail, s), 0.8)

    def nodes(entry, prefix):
        for one in entry["nodes"]:
            if one["name"] == "RHelm":
                one.pop("track")
                one.update(keys=STILL, spin=turn((0, 0, 1), 0.55))
        for k, (_y, _far, _size, way, _start) in enumerate(v.SHOAL):
            node(entry, prefix, f"RFish{k}", f"fish{k}", v.TANK, spin=turn((0, 1, 0), -way * (0.62 + 0.21 * k)))
        node(entry, prefix, "RParrot", "parrot", v.PARROT, swing=[0.0, 1.0, 0.0, 0.200, 1.3, 0.0])
        node(entry, prefix, "RPlume", "plume", v.HEAD @ Vector(v.PLUMES[1][0]), "Head", swing=[*bj.vec(Vector((0.62, 0.0, 0.78)).normalized()), 0.060, 1.40, 0.6])
        for i, s in enumerate((1, -1)):
            node(entry, prefix, f"RSail{i}", f"sail{i}", v.ROOT(s), swing=[*bj.vec(Vector((0.10, 1.0 * s, 0.22 * s)).normalized()), 0.085, 1.30, 0.0])
            node(entry, prefix, f"RTail{i}", f"tail{i}", v.TAIL_AT(s), swing=[*bj.vec(Vector((1.0, 0.0, 0.35 * s)).normalized()), 0.120, 1.45, 1.1 * i])
    return parts, nodes


def bigorna_forja(v):
    v.APART = True
    parts = {f"fire{k}": loose(v.flames, k) for k in range(len(v.CHIMNEYS))}

    def nodes(entry, prefix):
        for k in range(len(v.CHIMNEYS)):
            m, ln, _r = v.chimney(k)
            node(entry, prefix, f"RFire{k}", f"fire{k}", m @ Vector((0, ln, 0)), spin=turn(m.to_3x3() @ Vector((0, 1, 0)), 2.6 + 0.7 * k))
    return parts, nodes


def bit_elite(v):
    WING_LIFT = 0.08
    parts = {"torso": loose(v.tails), "fore_l": loose(v.shield)}
    for i, side in enumerate((1, -1)):
        parts[f"wing{i}"] = loose(v.wing_arm, side)
        for k in range(len(v.BLADES)):
            parts[f"quill{i}{k}"] = lambda p, k=k, side=side: v.wing_blade(jogo.Placed(p), k, side)

    def nodes(entry, prefix):
        for i, side in enumerate((1, -1)):
            plane = v.wing_plane(side)
            out = plane.to_3x3() @ Vector((1, 0, 0))
            lift = Vector((0, 1, 0)).cross(out).normalized()
            node(entry, prefix, f"RWing{i}", f"wing{i}", plane.translation, wing=[*bj.vec(-lift), WING_LIFT])
            for k in range(len(v.BLADES)):
                rest, spread = (v.blade_frame(k, side, w) for w in (0.0, 1.0))
                a, b = rest.to_3x3() @ Vector((0, 1, 0)), spread.to_3x3() @ Vector((0, 1, 0))
                node(entry, prefix, f"RQuill{i}{k}", f"quill{i}{k}", rest.translation, f"RWing{i}", quill=[*bj.vec(a.cross(b).normalized()), round(a.angle(b) - WING_LIFT, 4)])
    return parts, nodes


def bit_mega(v):
    """A transformação da LUTA: a auréola roda à volta da cabeça, e as penas e as abas baloiçam cada uma por si. Os dois braços são canhão."""
    parts = {"halo": light(loose(v.halo), 0.8)}
    for i, s in enumerate((1, -1)):
        parts[f"tail{i}"] = loose(v.tail, s)
        for k in range(len(v.FEATHERS)):
            parts[f"feather{k}{i}"] = loose(v.feather, k, s)

    def nodes(entry, prefix):
        entry["twin"] = True
        for one in entry["nodes"]:
            if one["name"] == "RFan":
                one["spin"][3] = 1.5
            elif one["name"].startswith("RJet"):
                one["spin"][3] *= 0.22
        node(entry, prefix, "RHalo", "halo", v.HALO, "Head", spin=turn(v.halo_frame().to_3x3() @ Vector((0, 0, 1)), 1.4))
        for i, s in enumerate((1, -1)):
            node(entry, prefix, f"RTail{i}", f"tail{i}", (0.066 * s, 1.225, 0.110), swing=[*bj.vec(Vector((1.0, 0.0, 0.4 * s)).normalized()), 0.110, 1.35, 0.9 * i])
            flap = v.wing_frame(s).to_3x3() @ Vector((0, 0, 1))
            for k in range(len(v.FEATHERS)):
                node(entry, prefix, f"RFeather{k}{i}", f"feather{k}{i}", v.feather_root(k, s), swing=[*bj.vec(flap.normalized()), 0.055 + 0.012 * k, 1.15, 0.6 * k + 0.2 * i])
    return parts, nodes


VERSIONS = {        # módulo do modelo: (cozinheiro, prefixo, ficheiro, o que tem a mais)
    "bit_elite": ("bit_estudante_jogo", "bite_", "bitelite.glb", bit_elite),
    "bit_mega": ("bit_estudante_jogo", "megab_", "megabit.glb", bit_mega),
    "eclipse_rubro": ("eclipse_novo_jogo", "eclipser_", "eclipserubro.glb", None),
    "salvo_blindado": ("salvo_novo_jogo", "salvoz_", "salvoblindado.glb", salvo_blindado),
    "orbita_dourada": ("orbita_novo_jogo", "orbitad_", "orbitadourada.glb", orbita_dourada),
    "broto_selvagem": ("broto_novo_jogo", "brotos_", "brotoselvagem.glb", broto_selvagem),
    "broto_flor": ("broto_novo_jogo", "brotof_", "brotoflor.glb", broto_flor),
    "bigorna_forja": ("bigorna_novo_jogo", "bigornaf_", "bigornaforja.glb", bigorna_forja),
    "rosca_turbo": ("rosca_novo_jogo", "roscat_", "roscaturbo.glb", rosca_turbo),
    "faisca_tempestade": ("faisca_novo_jogo", "faiscat_", "faiscatempestade.glb", None),
    "faisca_celeste": ("faisca_novo_jogo", "faiscac_", "faiscaceleste.glb", faisca_celeste),
    "batida_neon": ("batida_novo_jogo", "batidax_", "batidaneon.glb", None),
    "gancho_mares": ("gancho_novo_jogo", "ganchom_", "ganchomares.glb", gancho_mares),
    "gancho_negro_novo": ("gancho_novo_jogo", "ganchoz_", "ganchonegro.glb", gancho_negro_novo),
}


def cook(name):
    cook_file, prefix, file_name, more = VERSIONS[name]
    v = importlib.import_module(name)
    parts, nodes = more(v) if more else ({}, None)
    jogo.VERSION.clear()
    jogo.VERSION.update(prefix=prefix, file=file_name, parts=parts, nodes=nodes, model=v)
    with v.dressed():
        runpy.run_path(str(HERE / (cook_file + ".py")), run_name="__main__")
    jogo.VERSION.clear()


if __name__ == "__main__":
    for wanted in list(VERSIONS) if sys.argv[1:] == ["tudo"] else sys.argv[1:]:
        cook(wanted)
