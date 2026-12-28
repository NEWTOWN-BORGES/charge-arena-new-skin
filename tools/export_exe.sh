#!/usr/bin/env bash
# Exporta o jogo para Windows (x86_64) num único .exe, com os gráficos no máximo, a partir do commit atual e sem mexer na
# pasta do projeto.
#
# Uso: tools/export_exe.sh <saida.exe> [versão] [features]
#   versão     por omissão o hash curto do commit
#   features   por omissão "open_test,pc_ultra" e os robôs novos. "pc_ultra" liga o aspeto da versão para PC
#              (scripts/presentation/pc_look.gd) e o arranjo para um ecrã deitado, com rato e teclado.
#
# Na cópia temporária, o projeto passa para o motor Forward+ (Vulkan; Direct3D 12 ou OpenGL onde não o haja) e os sombreadores
# são adaptados a ele (tools/pc/sombreadores.py). O .pck vai dentro do .exe. Não é assinado: o Windows avisa ("O Windows
# protegeu o PC") e corre com "Mais informações" › "Executar mesmo assim".
set -euo pipefail

novos="bit_novo,salvo_novo,broto_novo,rosca_novo,bigorna_novo,batida_novo,gancho_novo,orbita_novo,faisca_novo,magnus_novo,helio_novo,eclipse_novo"
out="$(realpath -m "${1:?caminho do .exe}")"
root="$(git rev-parse --show-toplevel)"
version="${2:-$(git -C "$root" rev-parse --short HEAD)}"
features="${3-open_test,pc_ultra,$novos}"

work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"

# Os cartões e os retratos dos robôs novos, por cima dos originais; e fora com o que só os antigos usavam.
total=0
for mark in ${features//,/ }; do
	if [[ "$mark" == *_novo ]] && [ -d "$work/art/$mark" ]; then
		cp "$work/art/$mark"/cards/*.png "$work"/art/ui/cards/robots/
		cp "$work/art/$mark"/portraits/*.png "$work"/art/robots/portraits/
		total=$((total + 1))
	fi
done
[ "$total" = 12 ] && python3 "$root/tools/slim_build.py" "$work"

python3 "$root/tools/pc/folhas_bd.py" "$work"
python3 "$root/tools/pc/sombreadores.py" "$work"
python3 - "$work" "$out" "$version" "$features" <<'EOF'
import re, sys
work, out, version, features = sys.argv[1:]
path = work + "/project.godot"
text = open(path, encoding="utf-8").read()
text = re.sub(r"^\[application\]\n", lambda m: m.group(0) + f'\nconfig/version="{version}"\n', text, count=1, flags=re.M)
text = text.replace('config/name="Charge Arena"', 'config/name="VOLTARA"', 1)
text = text.replace('config/features=PackedStringArray("4.7", "GL Compatibility")', 'config/features=PackedStringArray("4.7", "Forward Plus")', 1)
def put(section, lines):
    """Acrescenta ou troca as chaves de uma secção."""
    global text
    at = re.search(rf"^\[{section}\]\n", text, flags=re.M)
    if at is None:
        text += f"\n[{section}]\n"
        at = re.search(rf"^\[{section}\]\n", text, flags=re.M)
    for line in lines:
        key = line.split("=", 1)[0]
        text, found = re.subn(rf"^{re.escape(key)}=.*$", lambda m: line, text, count=1, flags=re.M)
        if not found:
            text = text[:at.end()] + line + "\n" + text[at.end():]
put("display", ["window/size/window_width_override=1600", "window/size/window_height_override=900", "window/size/mode=3"])
put("rendering", [
    'renderer/rendering_method="forward_plus"',
    'rendering_device/driver.windows="vulkan"',
    "rendering_device/fallback_to_d3d12=true",
    "rendering_device/fallback_to_opengl3=true",
    "textures/vram_compression/import_s3tc_bptc=true",
    "textures/vram_compression/import_etc2_astc=false",
    "textures/default_filters/anisotropic_filtering_level=4",
    "lights_and_shadows/directional_shadow/size=8192",
    "lights_and_shadows/directional_shadow/16_bits=true",
    "lights_and_shadows/directional_shadow/soft_shadow_filter_quality=5",
    "lights_and_shadows/positional_shadow/soft_shadow_filter_quality=4",
    "lights_and_shadows/positional_shadow/atlas_size=4096",
    "environment/glow/upscale_mode=1",
    "mesh_lod/lod_change/threshold_pixels=0.0",
])
open(path, "w", encoding="utf-8").write(text)

presets = work + "/export_presets.cfg"
cfg = open(presets, encoding="utf-8").read()
index = len(re.findall(r"^\[preset\.\d+\]$", cfg, flags=re.M))
left_out = re.search(r'^exclude_filter="([^"]*)"', cfg, flags=re.M).group(1)
numbers = version if re.fullmatch(r"\d+\.\d+\.\d+", version) else "0.0.0"
cfg += f"""
[preset.{index}]

name="Windows"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features="{features}"
export_filter="all_resources"
include_filter="art/story/comic/paginas/*.page,art/voltara/mapa.json,art/fps/*.json,art/fight/*.json"
exclude_filter="{left_out},art/story/comic/T1-*,hosting/*,server/*,store/*"
export_path="{out}"

[preset.{index}.options]

binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
codesign/enable=false
application/modify_resources=true
application/icon="res://art/icon/broto_icon.png"
application/product_name="VOLTARA"
application/file_description="VOLTARA"
application/file_version="{numbers}.0"
application/product_version="{numbers}.0"
application/export_angle=2
application/export_d3d12=2
"""
open(presets, "w", encoding="utf-8").write(cfg)
EOF
mkdir -p "$(dirname "$out")"
(cd "$work" && godot --headless --editor --import) || (cd "$work" && godot --headless --editor --import)
(cd "$work" && godot --headless --export-release "Windows" "$out")
ls -lh "$out"
