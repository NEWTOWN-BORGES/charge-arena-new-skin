"""Os renders comuns aos robôs novos: `run(modelo)` dá os comandos do script de cada robô.

    estudio <pasta> [vistas]   frente, três quartos, lado e costas
    braco <pasta> [t...]       a mão a transformar-se na arma
    perto <pasta> [nomes]      grandes planos (CLOSE_UPS do modelo)
    escala <pasta>             ao lado dos outros robôs novos
    blend <saída.blend>
(BROTO_RAPIDO=0.5 e BROTO_AMOSTRAS=12 para provas rápidas; BROTO_FIOS=2 para correr dois ao mesmo tempo.)

O módulo do modelo dá NAME, PALETTE, FINISH, HEIGHT, CLOSE_UPS, ELBOW, WRIST, build_body, bones e arm_motion.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
from mech_kit import at  # noqa: E402

SHOTS = {"frente": (0.0, 0.04, -1.0), "tres_quartos": (-0.62, 0.10, -0.78), "lado": (-1.0, 0.03, 0.0), "costas": (0.45, 0.14, 0.88)}


def scene(mod, rig=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = bn.Model()
    mod.build_body(model)
    mats = bn.materials("estudio", "calmo", mod.PALETTE)
    for role, (rough, metal) in mod.FINISH.items():
        bsdf = mats[role].node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value = rough, metal
    mats["face"] = mats["screen"]
    if hasattr(mod, "finish"):
        mod.finish(mats)
    arm = bn.make_rig(mod.bones()) if rig else None
    if arm is not None:
        arm.name = arm.data.name = mod.NAME + "_esqueleto"
    objs = bn.make_objects(model, mats, arm)
    reveal(mod, objs, 0.0)
    return objs, arm, mats


def reveal(mod, objs, t):
    """Esconde as peças que no instante `t` da transformação ainda estão dentro do braço (`SHOW` do modelo) ou que já lá
    entraram (`HIDE`, só no braço direito)."""
    for ob in objs:
        for name, start in getattr(mod, "SHOW", {}).items():
            if ob.name.startswith(name):
                ob.hide_render = t < start
        for name, end in getattr(mod, "HIDE", {}).items():
            if ob.name.startswith(name) and ob.name.split("__")[0].endswith(".R") and not ob.name.startswith("dedos"):
                ob.hide_render = t >= end


def folder(path):
    out = Path(path)
    out.mkdir(parents=True, exist_ok=True)
    return out


def estudio(mod, outdir, names=()):
    out = folder(outdir)
    scene(mod)
    cam = br.stage(900, 1200)
    for name, d in SHOTS.items():
        if not names or name in names:
            bn.aim(cam, (0, mod.HEIGHT * 0.5, 0.02), d, dist=mod.HEIGHT * 3.65)
            bn.shot(out / f"estudio-{name}.png")


def braco(mod, outdir, times=()):
    out = folder(outdir)
    objs, _arm, _mats = scene(mod)
    cam = br.stage(520, 760, 64, floor=False)
    F = bn.limb(mod.ELBOW, mod.WRIST, 1)
    bn.show(objs, lambda n: n.endswith(".R") and n.startswith(mod.ARM_PIECES) and not n.startswith("dedos"))
    ln = (mod.ELBOW - mod.WRIST).length
    bn.aim(cam, at(F, 0, -ln * getattr(mod, "ARM_LOOK", 0.85), 0), F.to_3x3() @ Vector(getattr(mod, "ARM_FROM", (0.62, 0.10, -0.78))), dist=ln * getattr(mod, "ARM_FAR", 9.6), up=F.to_3x3() @ Vector((0, 1, 0)))
    for t in [float(x) for x in times] or [0.0, 0.16, 0.30, 0.44, 0.58, 0.72, 0.86, 1.0]:
        br.apply_motion(objs, mod.arm_motion(t), ".R")
        reveal(mod, objs, t)
        bn.shot(out / f"braco-{int(round(t * 100)):03d}.png")


def perto(mod, outdir, names=()):
    out = folder(outdir)
    scene(mod)
    cam = br.stage(700, 700, 40, floor=False)
    for name, target, d, dist in mod.CLOSE_UPS:
        if not names or name in names:
            bn.aim(cam, target, d, dist=dist)
            bn.shot(out / f"perto-{name}.png")


def escala(mod, outdir):
    import rosca_novo as rn
    import salvo_novo as sn
    import bigorna_novo as bg
    import batida_novo as bt
    import gancho_novo as gn
    import orbita_novo as on
    import faisca_novo as fn
    out = folder(outdir)
    row = [other for other in (br, gn, on, sn, bt, rn, bg, bn, fn) if other.__file__ != mod.__file__]      # do mais baixo ao mais alto
    scene(mod, False)
    place = {other.__file__: 1.10 * (len(row) // 2 - k + (0 if k < len(row) // 2 else -1)) for k, other in enumerate(row)}
    for other in row:
        x = place[other.__file__]
        model = bn.Model()
        other.build_body(model)
        mats = bn.materials("estudio", "calmo", other.PALETTE)
        if other is br:
            br.set_mood(mats, "calmo")
        elif other is not bn:
            mats["face"] = mats["screen"]
        if hasattr(other, "finish"):
            other.finish(mats)
        objs = bn.make_objects(model, mats)
        if other is bn:
            bn.set_state(objs)
        reveal(other, objs, 0.0)
        for ob in objs:
            ob.location += Vector((x, 0, 0))
    cam = br.stage(1900, 900)
    mid = (max(place.values()) + min(place.values())) / 2
    bn.aim(cam, (mid, 1.02, 0), (-0.10, 0.07, -0.99), dist=12.4 if len(row) < 6 else 14.0 if len(row) < 7 else 15.8 if len(row) < 8 else 17.6)
    bn.shot(out / "escala.png")


def run(mod):
    args = sys.argv[1:]
    cmd = args[0] if args else ""
    if cmd in ("estudio", "braco", "perto"):
        {"estudio": estudio, "braco": braco, "perto": perto}[cmd](mod, args[1], args[2:])
    elif cmd == "escala":
        escala(mod, args[1])
    elif cmd == "blend":
        scene(mod)
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[1]).resolve()), compress=True)
    elif cmd in getattr(mod, "COMMANDS", {}):
        mod.COMMANDS[cmd](*args[1:])
    else:
        raise SystemExit(mod.__doc__)
