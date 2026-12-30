#!/usr/bin/env python3
"""Tira da cópia de exportação o que só os robôs do desenho antigo usavam (os 48 fillers e os doze originais).

Uso: tools/slim_build.py <pasta da cópia>      (chamado por tools/export_apk.sh; nunca na pasta do projeto)

- kits antigos (kit.glb, heroic_cast.glb…): ficam só as peças que o jogo de hoje pede, isto é, as que aparecem nas
  receitas dos robôs novos ("alt" e "station" do roster.json), pelo nome nos scripts ("env_lamp") ou por um nome feito
  na hora ("env_bush_%d"), mais as cópias leves ("lo_…") de cada uma;
- imagens dos robôs que não estão no jogo (Skins.in_game): cartões, retratos e caras da história;
- os robôs antigos em miniatura do mapa e as letras que a interface já não usa;
- o mundo e a imagem das primeiras arenas, que nada no jogo abre.
"""
from __future__ import annotations

import json
import re
import struct
import sys
from pathlib import Path

KITS = ["kit", "heroic_cast", "eclipse16", "batida13", "rosca13", "bricks13", "monstros"]
CAST = 72
GONE_ARENAS = ["art/worlds/jardim.glb", "art/ui/treino/sala_arena.jpg"]


def read_glb(path: Path) -> tuple[dict, bytes]:
    raw = path.read_bytes()
    size = struct.unpack("<I", raw[12:16])[0]
    return json.loads(raw[20:20 + size]), raw[28 + size:]


def write_glb(path: Path, gltf: dict, blob: bytes) -> None:
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    raw = struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob))
    raw += struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob
    path.unlink()          # um ficheiro novo: a cópia pode ter ligações diretas para o projeto
    path.write_bytes(raw)


def strip(path: Path, wanted: set[str]) -> tuple[int, int]:
    """Deixa no kit só as peças (nós de topo) de `wanted`; devolve quantas havia e quantas ficaram."""
    gltf, blob = read_glb(path)
    assert not gltf.get("skins") and not gltf.get("images"), path.name
    roots = gltf["scenes"][0]["nodes"]
    keep = [r for r in roots if gltf["nodes"][r]["name"] in wanted]
    if not keep:           # os scripts carregam o ficheiro na mesma: fica uma peça, a mais pequena
        weight = lambda r: sum(gltf["accessors"][a]["count"] for c in [r] + gltf["nodes"][r].get("children", []) if "mesh" in gltf["nodes"][c]
                               for p in gltf["meshes"][gltf["nodes"][c]["mesh"]]["primitives"] for a in p["attributes"].values())
        keep = [min(roots, key=weight)]
    nodes: list[int] = []

    def walk(i: int) -> None:
        nodes.append(i)
        for child in gltf["nodes"][i].get("children", []):
            walk(child)

    for root in keep:
        walk(root)
    new_node = {old: new for new, old in enumerate(nodes)}
    meshes = sorted({gltf["nodes"][i]["mesh"] for i in nodes if "mesh" in gltf["nodes"][i]})
    new_mesh = {old: new for new, old in enumerate(meshes)}
    used: list[int] = []
    for m in meshes:
        for prim in gltf["meshes"][m]["primitives"]:
            for a in list(prim["attributes"].values()) + ([prim["indices"]] if "indices" in prim else []):
                if a not in used:
                    used.append(a)
    new_accessor = {old: new for new, old in enumerate(used)}
    views: dict[int, int] = {}
    out_views: list[dict] = []
    out = bytearray()
    for a in used:
        v = gltf["accessors"][a]["bufferView"]
        if v in views:
            continue
        view = dict(gltf["bufferViews"][v])
        start = view.get("byteOffset", 0)
        out += b"\0" * (-len(out) % 4)
        view["byteOffset"] = len(out)
        out += blob[start:start + view["byteLength"]]
        views[v] = len(out_views)
        out_views.append(view)
    fresh = {k: v for k, v in gltf.items() if k in ("asset", "materials", "extensionsUsed", "extensionsRequired")}
    fresh["scene"] = 0
    fresh["scenes"] = [dict(gltf["scenes"][0], nodes=[new_node[r] for r in keep])]
    fresh["nodes"] = []
    for i in nodes:
        node = dict(gltf["nodes"][i])
        if "children" in node:
            node["children"] = [new_node[c] for c in node["children"]]
        if "mesh" in node:
            node["mesh"] = new_mesh[node["mesh"]]
        fresh["nodes"].append(node)
    fresh["meshes"] = []
    for m in meshes:
        mesh = json.loads(json.dumps(gltf["meshes"][m]))
        for prim in mesh["primitives"]:
            prim["attributes"] = {k: new_accessor[v] for k, v in prim["attributes"].items()}
            if "indices" in prim:
                prim["indices"] = new_accessor[prim["indices"]]
        fresh["meshes"].append(mesh)
    fresh["accessors"] = [dict(gltf["accessors"][a], bufferView=views[gltf["accessors"][a]["bufferView"]]) for a in used]
    fresh["bufferViews"] = out_views
    fresh["buffers"] = [{"byteLength": len(out)}]
    write_glb(path, fresh, bytes(out))
    return len(roots), len(keep)


def strings(value, into: set[str]) -> set[str]:
    if isinstance(value, str):
        into.add(value)
    elif isinstance(value, dict):
        for key, item in value.items():
            into.add(key)
            strings(item, into)
    elif isinstance(value, list):
        for item in value:
            strings(item, into)
    return into


def wanted_parts(root: Path, names: set[str]) -> set[str]:
    roster = json.loads((root / "art/robots/roster.json").read_text())
    text = "\n".join(p.read_text(encoding="utf-8") for p in (root / "scripts").rglob("*.gd")
                     if not {"castle_siege", "brawl"} & set(p.relative_to(root).parts))
    asked = strings(roster["alt"], set()) | strings(roster["station"], set())
    asked |= set(re.findall(r'"([A-Za-z0-9_]+)"', text))
    made = [re.escape(f).replace("%d", r"\d+").replace("%s", r"\w+") for f in set(re.findall(r'"([A-Za-z0-9_]*%[ds][A-Za-z0-9_%]*)"', text))]
    made += [re.escape(f) + r"\w+" for f in set(re.findall(r'"([a-z0-9]{3,}_)" ?\+', text))]
    made = [re.compile("^" + f + "$") for f in made if not f.startswith(r"\w")]
    keep = {n for n in names if n in asked or any(f.match(n) for f in made)}
    return keep | {n for n in names if n.startswith("lo_") and n[3:] in keep}


def keep_map_friends(root: Path) -> None:
    # O elenco redesenhado só tem os lutadores. Os amigos do mapa vivem
    # no ficheiro antigo, mesmo quando nenhum dos pilotos antigos vai no APK.
    folder = root / "art/voltara"
    old, fresh = folder / "robos.glb", folder / "robos_novos.glb"
    if not (old.exists() and fresh.exists()):
        return
    friends = json.loads((folder / "mapa.json").read_text())["amigos"]
    roster = {node["name"].split("_")[1] for node in read_glb(fresh)[0]["nodes"]
              if node.get("name", "").startswith("robo_")}
    keep = {f"robo_{key}" for season in friends.values() for key in season if key not in roster}
    if keep:
        strip(old, keep)
        actual = {node.get("name") for node in read_glb(old)[0]["nodes"]}
        if not keep.issubset(actual):
            raise ValueError(f"Faltam miniaturas no mapa: {keep - actual}")
    else:
        old.unlink()
        old.with_suffix(".glb.import").unlink(missing_ok=True)


def main() -> None:
    root = Path(sys.argv[1]).resolve()
    assert not (root / ".git").exists(), "só na cópia de exportação"
    in_game = int(re.search(r"^static var in_game := (\d+)", (root / "scripts/progression/skins.gd").read_text(), re.M).group(1))
    kits = [root / f"art/robots/{k}.glb" for k in KITS]
    names = {g["nodes"][r]["name"] for g in (read_glb(k)[0] for k in kits) for r in g["scenes"][0]["nodes"]}
    wanted = wanted_parts(root, names)
    before = after = 0
    for kit in kits:
        before += kit.stat().st_size
        had, kept = strip(kit, wanted)
        after += kit.stat().st_size
        print(f"{kit.name}: {kept} de {had} peças, {kit.stat().st_size / 1e6:.1f} MB")
    print(f"kits: {before / 1e6:.1f} -> {after / 1e6:.1f} MB")
    gone = 0
    for skin in range(in_game, CAST):
        for folder, name in (("art/ui/cards/robots", f"cast_{skin}"), ("art/robots/portraits", f"cast_{skin}"), ("art/story/faces", f"{skin}")):
            for picture in (root / folder).glob(f"{name}*.png*"):
                if re.match(rf"^{name}(_[a-z]+)?\.png(\.import)?$", picture.name):
                    gone += picture.stat().st_size
                    picture.unlink()
    keep_map_friends(root)
    for name in GONE_ARENAS:
        for picture in (root / name, root / f"{name}.import"):
            picture.unlink(missing_ok=True)
    scripts = "\n".join(p.read_text(encoding="utf-8") for p in (root / "scripts").rglob("*.gd"))
    for font in ("LilitaOne-Regular.ttf", "Rubik-Variable.ttf"):
        if font not in scripts:
            (root / "art/fonts" / font).unlink(missing_ok=True)
            (root / "art/fonts" / f"{font}.import").unlink(missing_ok=True)
    print(f"imagens dos robôs que saíram: {gone / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
