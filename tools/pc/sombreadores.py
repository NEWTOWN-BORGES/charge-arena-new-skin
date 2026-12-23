#!/usr/bin/env python3
"""Passa os sombreadores 3D do jogo, feitos para o motor dos telemóveis, para o motor do PC (Forward+), na pasta de trabalho
da exportação (tools/export_exe.sh); a pasta do projeto fica como está.

O motor dos telemóveis (Compatibility) entrega as cores aos sombreadores tal como estão escritas (sRGB), deixa-os fazer as
contas assim e só no fim converte ALBEDO e EMISSION para luz linear. O do PC converte à entrada e espera luz linear à saída:
sem isto, tudo o que o jogo pinta à mão saía lavado. Aqui tira-se a conversão da entrada e põe-se a mesma no fim de cada um,
para as cores serem as que foram afinadas nos telemóveis.

Uso: tools/pc/sombreadores.py <pasta do projeto>
"""
import pathlib
import re
import sys

LINEAR = """vec3 pc_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(PC_TETO));
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

"""


# A luz dos tiros, das abilidades e dos aceleradores: num ecrã de PC é mais forte do que o branco, e o brilho do ecrã
# (pc_look.gd, glow) apanha-a. Só o miolo: um halo fraco fica como está.
LIGHT = {
    "laser": 2.6, "fx_particle": 2.0, "light_beam": 1.8, "fx_light": 1.8, "fx_energy": 1.6, "fx_orb": 1.6, "fx_floor": 1.4,
    "fx_holo": 1.5, "fx_shield": 1.4, "fx_acid": 1.3, "combat_front": 1.8, "void_wave": 1.5, "energy_gate": 1.6,
    "acelerador": 1.5, "robot_spark": 2.0, "robot_smear": 1.4, "cenario_chama": 1.6,
}


def without_hint(text: str) -> str:
    """Nenhuma cor é convertida à entrada: sai o «source_color» e, nas uniformes que recebem cores, entra a dica que o proíbe («source_color, color_conversion_disabled»)
    (sem ela, o motor do PC converte na mesma tudo o que lhe chega como Color)."""
    def line(match):
        kind, name, hints, tail = match.group(1), match.group(2), match.group(3) or "", match.group(4)
        kept = [h.strip() for h in re.split(r",(?![^()]*\))", hints) if h.strip() not in ("source_color", "")]
        if kind in ("vec3", "vec4") and not kept and "[" not in name:
            kept = ["source_color", "color_conversion_disabled"]
        return f"uniform {kind} {name}" + (" : " + ", ".join(kept) if kept else "") + tail
    return re.sub(r"uniform\s+(\w+)\s+(\w+(?:\[[^\]]*\])?)\s*(?::\s*([^;=]*?))?(\s*(?:=[^;]*)?;)", line, text)


def body_end(text: str, start: int) -> int:
    depth = 0
    for i in range(text.index("{", start), len(text)):
        depth += (text[i] == "{") - (text[i] == "}")
        if depth == 0:
            return i
    raise ValueError("chavetas")


def ported(text: str, kind: str, light: float = 0.0) -> str:
    text = without_hint(text)
    # Os poucos que já distinguiam os motores fazem as contas dos telemóveis, e a conversão é a de todos, no fim. (O traço da
    # banda desenhada pergunta-o por causa da profundidade, não da cor: esse fica.)
    if "depth_tex" not in text:
        text = text.replace("#if CURRENT_RENDERER == RENDERER_COMPATIBILITY", "#if 1")
    entry = {"spatial": "void fragment()", "sky": "void sky()"}[kind]
    at = text.find(entry)
    if at < 0:
        return text
    outputs = ["COLOR"] if kind == "sky" else [name for name in ("ALBEDO", "EMISSION") if re.search(rf"\b{name}\b", text[at:body_end(text, at)])]
    end = body_end(text, at)
    ceiling = "2.2"
    # (Num computador sem Vulkan, o jogo abre no motor dos telemóveis, com este mesmo ficheiro: aí não se converte nada.)
    tail = "#if CURRENT_RENDERER != RENDERER_COMPATIBILITY\n" + "".join(f"\t{name} = pc_linear({name});\n" for name in outputs)
    if light and "ALBEDO" in outputs:
        tail += f"\tALBEDO *= mix(1.0, {light:.2f}, smoothstep(0.10, 0.80, max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b))));\n"
    tail += "#endif\n"
    return text[:at] + LINEAR.replace("PC_TETO", ceiling) + text[at:end].rstrip() + "\n" + tail + text[end:]


def main() -> None:
    root = pathlib.Path(sys.argv[1])
    done = 0
    shaders = root / "shaders"
    includes = {}
    for path in sorted(shaders.glob("*.gdshader")):
        text = path.read_text(encoding="utf-8")
        kind = re.search(r"shader_type\s+(\w+)", text).group(1)
        if kind not in ("spatial", "sky"):
            continue
        for name in re.findall(r'#include "res://shaders/([^"]+)"', text):
            includes[name] = kind
        path.write_text(ported(text, kind, LIGHT.get(path.stem, 0.0)), encoding="utf-8")
        done += 1
    for name, kind in includes.items():
        path = shaders / name
        path.write_text(ported(path.read_text(encoding="utf-8"), kind), encoding="utf-8")
        done += 1
    # Os sombreadores escritos dentro dos guiões, e a cor dos vértices dos materiais do motor.
    for path in sorted((root / "scripts").rglob("*.gd")):
        text = new = path.read_text(encoding="utf-8")
        for block in re.findall(r'"""(?:(?!""").)*?shader_type spatial(?:(?!""").)*?"""', text, flags=re.S):
            new = new.replace(block, '"""' + ported(block[3:-3], "spatial") + '"""')
            done += 1
        new = re.sub(r"^(\s*)(\w+)\.vertex_color_use_as_albedo = true[ \t]*$", r"\1\2.vertex_color_use_as_albedo = true\n\1\2.vertex_color_is_srgb = true", new, flags=re.M)
        if new != text:
            path.write_text(new, encoding="utf-8")
    print(f"sombreadores do PC: {done}")


if __name__ == "__main__":
    main()
