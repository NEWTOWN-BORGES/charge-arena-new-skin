"""Galeria dos robôs descartados: cada versão antiga que ainda se consegue montar.

As peças vêm do registo do kit tal como foram registadas da PRIMEIRA vez (antes de os
redesenhos as substituírem com o mesmo nome): o GANCHO v2 e o escafandro do mech_cast, o SALVO
e o BIT antigos, e todas as gerações do mech_cast (v2 a v11). A geração 1 (as peças genéricas
do robot_kit) é reconstruída pelo tema de cada robô.

    python3 tools/blender/relic_gallery.py OUT_DIR [--catalog docs/descartados/catalogo.json] [--samples N] [--only PREFIXO]
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import relic_cast
import robot_kit as rk  # noqa: E402
import mech_kit  # noqa: E402
import mech_cast  # noqa: E402
import mech_parts  # noqa: E402
import design_sheet as ds  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = Path(args[0])
SAMPLES = int(args[args.index("--samples") + 1]) if "--samples" in args else 24
ONLY = args[args.index("--only") + 1] if "--only" in args else ""
OUT.mkdir(parents=True, exist_ok=True)

ORIG = rk.FIRST_PARTS

ROSTER = json.loads((ds.ROOT / "art" / "robots" / "roster.json").read_text())
CAST = {e["name"]: e for e in ROSTER["cast"]}
NAMES = {"salvo": "SALVO", "bigorna": "BIGORNA", "batida": "BATIDA", "rosca": "ROSCA", "broto": "BROTO",
         "gancho": "GANCHO", "faisca": "FAÍSCA", "orbita": "ÓRBITA", "eclipse": "ECLIPSE", "helio": "HÉLIO",
         "magnus": "MAGNUS", "bit": "BIT"}
DICTS = {"salvo": "SALVO", "bigorna": "BIGORNA", "batida": "BATIDA", "rosca": "ROSCA", "broto": "BROTO",
         "gancho": "GANCHO", "faisca": "FAISCA", "orbita": "ORBITA", "eclipse": "ECLIPSE", "helio": "HELIO",
         "magnus": "MAGNUS", "bit": None}
SHORT = {"eclipse": "E", "orbita": "O", "batida": "B", "magnus": "M", "faisca": "F", "helio": "H", "rosca": "R"}

# O que o jogo usa hoje (para separar o atual do descartado).
CURRENT = set()
for e in ROSTER["cast"][:12]:
    for v in e.get("parts", {}).values():
        if isinstance(v, str) and v:
            CURRENT.add(v)


def hip_of(prefix, version):
    for key in (f"{SHORT.get(prefix, '')}{version}", f"{DICTS.get(prefix) or ''}{version}", DICTS.get(prefix) or ""):
        d = getattr(mech_cast, key, None) if key else None
        if isinstance(d, dict) and "hip" in d:
            return list(d["hip"])
    if prefix == "bit":
        return list(mech_kit.BIT["hip"]) if "hip" in mech_kit.BIT else list(rk.LEG_PIVOT)
    return list(rk.LEG_PIVOT)


def overridden(name):
    return name in rk.PARTS and ORIG.get(name) is not rk.PARTS[name]


CATALOG = args[args.index("--catalog") + 1] if "--catalog" in args else ""
selected = json.loads(Path(CATALOG).read_text())["relics"] if CATALOG else []
# Há modelos antigos que ainda partilham o tronco com o atual.
requested = {r["id"] for r in selected}
if len(requested) != len(selected):
    raise ValueError("Identificador de relíquia repetido no catálogo")
# Troncos reutilizados nos redesenhos, já presentes na folha original de 48 versões.
SHARED = {"eclipse5", "orbita9", "faisca9"}
VERSIONS = []
for prefix in NAMES:
    for v in range(2, 17):
        torso = next((n for n in (f"{prefix}{v}_torso", f"{prefix}{v}_hull") if n in ORIG), "")
        if not torso:
            continue
        own = lambda slot: f"{prefix}{v}_{slot}" if f"{prefix}{v}_{slot}" in ORIG else ""
        gen2 = lambda slot: f"{prefix}2_{slot}" if f"{prefix}2_{slot}" in ORIG else ""
        head = own("head") if torso.endswith("_torso") else ""
        legs = f"{prefix}{v}_leg" if f"{prefix}{v}_leg_l" in ORIG else (f"{prefix}2_leg" if f"{prefix}2_leg_l" in ORIG else "")
        if not legs:
            continue
        parts = {"head": head, "torso": torso, "shoulders": own("shoulders") or gen2("shoulders"),
                 "arm": own("arm") or gen2("arm"), "gun": own("gun") or gen2("gun"), "legs": legs}
        discarded = torso not in CURRENT or overridden(torso) or (head and overridden(head))
        if not discarded and f"{prefix}{v}" not in requested and f"{prefix}{v}" not in SHARED:
            continue
        label = f"{NAMES[prefix]} v{v}" + (" (casco)" if torso.endswith("_hull") else "")
        VERSIONS.append({"id": f"{prefix}{v}", "label": label, "base": NAMES[prefix], "parts": parts,
                         "hip": hip_of(prefix, v)})

# Geração 1: as peças genéricas, montadas pelo tema de cada robô (reconstrução).
GEN1 = {
    "BIT": dict(head="head_box", top="top_antenna", torso="torso_std", shoulders="shoulders_round", back="back_pack", arm="arm_std", legs="leg_std", gun="gun_cannon"),
    "SALVO": dict(head="head_wide", top="top_handle", torso="torso_heavy", shoulders="shoulders_pod", back="back_tanks", arm="arm_heavy", legs="leg_tread", gun="gun_twin"),
    "ÓRBITA": dict(head="head_round", top="top_dish", torso="torso_core", shoulders="shoulders_round", spin="spin_orbit", arm="arm_slim", legs="leg_hover", gun="gun_scope"),
    "BROTO": dict(head="head_round", top="top_leaves", torso="torso_barrel", shoulders="shoulders_round", back="back_planter", arm="arm_std", legs="leg_wheel", gun="gun_seed"),
    "BIGORNA": dict(head="head_wide", top="top_beacon", torso="torso_heavy", shoulders="shoulders_block", back="back_tanks", arm="arm_heavy", legs="leg_heavy", gun="gun_drill"),
    "ECLIPSE": dict(head="head_tall", top="top_horns", torso="torso_slim", shoulders="shoulders_spike", back="back_cape", arm="arm_claw", legs="leg_slim", gun="gun_lance"),
    "ROSCA": dict(head="head_box", top="top_goggles", torso="torso_std", shoulders="shoulders_block", back="back_toolbox", arm="arm_std", legs="leg_wheel", gun="gun_wrench"),
    "FAÍSCA": dict(head="head_slant", top="top_rods", torso="torso_slim", shoulders="shoulders_wing", back="back_coil", arm="arm_slim", legs="leg_bird", gun="gun_tesla"),
    "BATIDA": dict(head="head_round", top="top_mohawk", torso="torso_slim", shoulders="shoulders_speaker", back="back_scarf", arm="arm_slim", legs="leg_std", gun="gun_horn"),
    "GANCHO": dict(head="head_slant", top="top_hood", torso="torso_barrel", shoulders="shoulders_round", back="back_rags", arm="arm_claw", legs="leg_std", gun="gun_blunder"),
    "HÉLIO": dict(head="head_visor", top="top_crest", torso="torso_core", shoulders="shoulders_wing", spin="spin_rays", back="back_cape", arm="arm_std", legs="leg_std", gun="gun_scepter"),
    "MAGNUS": dict(head="head_visor", top="top_crest", torso="torso_heavy", shoulders="shoulders_spike", spin="spin_laurel", back="back_cape", arm="arm_heavy", legs="leg_heavy", gun="gun_gauntlet"),
}
prefix_by_base = {base: prefix for prefix, base in NAMES.items()}
for base, parts in GEN1.items():
    if all(p in ORIG for p in parts.values()):
        VERSIONS.insert(0, {"id": "v1_" + prefix_by_base[base], "label": f"{base} v1", "base": base, "parts": parts,
                            "hip": list(rk.LEG_PIVOT)})

if CATALOG:
    by_id = {v["id"]: v for v in VERSIONS}
    chosen = []
    for r in selected:
        v = dict(by_id[r["id"]])
        v["palette"] = r["palette"]
        v["label"] = r["name"]
        chosen.append(v)
    VERSIONS = chosen
if ONLY:
    VERSIONS = [v for v in VERSIONS if v["id"].startswith(ONLY)]
if not VERSIONS:
    raise ValueError("Nenhuma versão selecionada")
print("VERSOES", len(VERSIONS), [v["label"] for v in VERSIONS])


def build(names):
    objects = {}
    for name in names:
        fn = ORIG.get(name)
        if fn is None:
            raise KeyError(name)
        rk.DETAIL = 1.0
        p = rk.Part(name)
        mech_parts.LAST_KNEE = None
        mech_parts.LAST_ANKLE = None
        mech_parts.LAST_TOE = None
        fn(p)
        root = bpy.data.objects.new(name, None)
        bpy.context.collection.objects.link(root)
        objects[name] = root
        meshes = list(p.meshes.items()) + [((role, zone), me) for (role, zone), me in p.zoned.items()]
        for key, me in meshes:
            role = key[0] if isinstance(key, tuple) else key
            for poly in me.polygons:
                poly.use_smooth = True
            me.set_sharp_from_angle(angle=0.7)
            me.materials.append(bpy.data.materials[role])
            obj = bpy.data.objects.new(f"{name}__{role}", me)
            bpy.context.collection.objects.link(obj)
            obj.parent = root
            obj.hide_render = True
    return objects


rk.reset()
needed = set()
for v in VERSIONS:
    for slot, name in v["parts"].items():
        if not name:
            continue
        if slot == "legs":
            needed |= {name + "_l", name + "_r"} if name + "_l" in ORIG else {name}
        else:
            needed.add(name)
objects = build(sorted(needed))
cam = ds.studio(380, 520, SAMPLES)
for v in VERSIONS:
    entry = dict(CAST.get(v["base"], {}))
    palette = v.get("palette") or entry.get("palette", {})
    parts = {k: n for k, n in v["parts"].items() if n and (n in objects or k == "legs")}
    if "legs" not in parts or not any((parts["legs"] + s) in objects or parts["legs"] in objects for s in ("_l", "")):
        raise ValueError(f"Sem pernas: {v}")
    created = ds.assemble(objects, {"parts": parts, "palette": palette, "hip": v["hip"]})
    top = max((o.matrix_world @ Vector(c)).z for o in created for c in o.bound_box)
    height = max(1.0, top)
    ds.shoot(cam, (0.55, 0.32, -0.8), (0, height * 0.5, 0), height * 1.25, OUT / f"{v['id']}.png")
    for o in created:
        bpy.data.objects.remove(o, do_unlink=True)
    print("FOTO", v["id"], v["label"])
recipes = []
for v in VERSIONS:
    recipe = {k: v[k] for k in ("id", "label", "base", "parts", "hip")}
    recipe["kit_parts"] = relic_cast.kit_parts(v["parts"], rk.RELIC_NAMES)
    recipes.append(recipe)
(OUT / "versions.json").write_text(json.dumps(recipes, ensure_ascii=False, indent=1))
print("FIM")
