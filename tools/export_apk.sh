#!/usr/bin/env bash
# Exporta um APK de teste a partir do commit atual, sem mexer na pasta do projeto.
#
# Uso: tools/export_apk.sh <saida.apk> [pacote] [nome da app] [versão] [features]
#   pacote     por omissão org.chargearena.teste (instala-se ao lado das outras versões)
#   nome       por omissão "Charge Arena Teste"
#   versão     por omissão o hash curto do commit
#   features   por omissão nenhuma; "open_test" faz a versão LAB (tudo desbloqueado)
#              "open_test,story_lab,redmi15c" abre a leitura por capítulos sem combates.
#   ícone      por omissão "bit"; usa art/icon/<ícone>_icon.png, _foreground e _background
#   arq        por omissão "arm64" (arm64-v8a); "arm32" faz o APK para telemóveis com Android
#              de 32 bits (armeabi-v7a), como os Android Go (ex.: Redmi A3); "all" leva os dois
#              (a versão para a loja: tools/build_aab.sh)
#
# Versão da loja: com STORE_KEYSTORE, STORE_ALIAS e STORE_PASS no ambiente assina com a chave
# de upload em vez da de depuração; VERSION_CODE define o número de versão (tem de subir a
# cada envio para a Google Play).
#
# Usa o preset "Android" só com arm64-v8a (os telemóveis atuais) e assina com a chave de
# depuração do Godot: serve para testes, não para distribuir. Precisa de
# `tools/setup_env.sh --android`.
set -euo pipefail

out="$(realpath -m "${1:?caminho do APK}")"
package="${2:-org.chargearena.teste}"
label="${3:-Charge Arena Teste}"
root="$(git rev-parse --show-toplevel)"
version="${4:-$(git -C "$root" rev-parse --short HEAD)}"
features="${5:-}"
icon="${6:-bit}"
arch="${7:-arm64}"
keystore="${HOME}/.local/share/godot/keystores/debug.keystore"

work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"
# As folhas aprovadas da BD (a lista está em comic_preview.gd): a pasta docs não entra no APK, por
# isso vão em bruto para art/. Os desenhos limpos ficam só no projeto, para a integração definitiva.
python3 - "$work" <<'EOF'
import pathlib, re, shutil, sys
work = pathlib.Path(sys.argv[1])
preview = work / "scripts/story/comic_preview.gd"
if preview.exists():
    out = work / "art/story/comic/paginas"
    out.mkdir(parents=True, exist_ok=True)
    for chapter, pages in re.findall(r'"id": "([\w-]+)"[^{}]*?"pages": (\d+)', preview.read_text(encoding="utf-8")):
        for n in range(1, int(pages) + 1):
            name = f"{chapter}-P{n:02d}"
            shutil.copy(work / f"docs/bd/paginas/{chapter}/{name}.webp", out / f"{name}.page")
    presets = work / "export_presets.cfg"
    text = presets.read_text(encoding="utf-8")
    text = text.replace('include_filter="', 'include_filter="art/story/comic/paginas/*.page,')
    text = text.replace('exclude_filter="', 'exclude_filter="art/story/comic/T1-*,')
    presets.write_text(text, encoding="utf-8")
    print("BD:", len(list(out.iterdir())), "folhas")
EOF
python3 - "$work/export_presets.cfg" "$out" "$package" "$label" "$version" "$features" "$icon" "$arch" <<'EOF'
import re, sys
path, out, package, label, version, features, icon, arch = sys.argv[1:]
text = open(path).read()
head, rest = text.split("[preset.1]", 1)
def put(key, value):
    global head
    head, count = re.subn(rf'^{re.escape(key)}=.*$', f'{key}={value}', head, count=1, flags=re.M)
    assert count == 1, key
put("export_path", f'"{out}"')
put("custom_features", f'"{features}"')
put("package/unique_name", f'"{package}"')
put("package/name", f'"{label}"')
put("version/name", f'"{version}"')
put("architectures/x86_64", "false")
put("architectures/arm64-v8a", "false" if arch == "arm32" else "true")
put("architectures/armeabi-v7a", "true" if arch in ("arm32", "all") else "false")
import os
if os.environ.get("VERSION_CODE"):
    put("version/code", os.environ["VERSION_CODE"])
put("launcher_icons/main_192x192", f'"res://art/icon/{icon}_icon.png"')
put("launcher_icons/adaptive_foreground_432x432", f'"res://art/icon/{icon}_foreground.png"')
put("launcher_icons/adaptive_background_432x432", f'"res://art/icon/{icon}_background.png"')
# The themed (monochrome) icon of Android 13+: without it the template points at a file it
# left out, and aapt2 refuses the APK when the App Bundle is built.
put("launcher_icons/adaptive_monochrome_432x432", f'"res://art/icon/{icon}_monochrome.png"')
open(path, "w").write(head + "[preset.1]" + rest)
EOF
mkdir -p "$(dirname "$out")"
# Versão leve dos APKs de teste: são enviados pelo chat, que não deixa descarregar ficheiros
# acima de ~100 MB. Só na cópia temporária (os ficheiros do projeto não mudam): as músicas
# reencodadas em Vorbis q2 (~96 kb/s) e os retratos da história limitados a 768 px (no ecrã
# ocupam no máximo meio ecrã de altura). As versões da loja (STORE_KEYSTORE) ficam inteiras;
# LITE=0 desliga, LITE=1 força.
lite="${LITE:-$([ -n "${STORE_KEYSTORE:-}" ] && echo 0 || echo 1)}"
if [ "$lite" = "1" ]; then
	if command -v ffmpeg > /dev/null; then
		for f in "$work"/audio/polished/music_*.ogg "$work"/audio/bots/music_*.ogg; do
			[ -f "$f" ] || continue
			ffmpeg -v error -y -i "$f" -map_metadata -1 -c:a libvorbis -q:a 2 "$f.leve.ogg"
			if [ "$(stat -c %s "$f.leve.ogg")" -lt "$(stat -c %s "$f")" ]; then
				mv "$f.leve.ogg" "$f"
			else
				rm "$f.leve.ogg"
			fi
		done
	else
		echo "AVISO: sem ffmpeg, as músicas vão inteiras" >&2
	fi
	sed -i 's|^process/size_limit=0$|process/size_limit=768|' "$work"/art/story/faces/*.import
fi
# A versão do Redmi 15C (marca "redmi15c") tem pouca memória: os cartões dos robôs (carregados
# todos com o menu), os retratos e as caras da história vão mais pequenos, só na cópia temporária.
# No ecrã de 720p do 15C não se nota, e ocupam menos de metade da memória de vídeo.
if [[ ",$features," == *",redmi15c,"* ]]; then
	find "$work"/art/ui/cards/robots -maxdepth 1 -name '*.png.import' -exec sed -i 's|^process/size_limit=0$|process/size_limit=512|' {} +
	find "$work"/art/robots/portraits -maxdepth 1 -name '*.png.import' -exec sed -i 's|^process/size_limit=0$|process/size_limit=256|' {} +
	find "$work"/art/story/faces -maxdepth 1 -name '*.png.import' -exec sed -i 's|^process/size_limit=[0-9]*$|process/size_limit=768|' {} +
	find "$work"/art/story/panels -maxdepth 1 -name '*.jpg.import' -exec sed -i 's|^process/size_limit=[0-9]*$|process/size_limit=512|' {} +
fi
# The first import of a fresh copy now and then crashes on the way out; a second pass
# picks up where it stopped.
(cd "$work" && godot --headless --editor --import) || (cd "$work" && godot --headless --editor --import)
(cd "$work" && GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${STORE_KEYSTORE:-$keystore}" \
	GODOT_ANDROID_KEYSTORE_RELEASE_USER="${STORE_ALIAS:-androiddebugkey}" \
	GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${STORE_PASS:-android}" \
	godot --headless --export-release "Android" "$out")
apksigner verify "$out"
ls -lh "$out"
size="$(stat -c %s "$out")"
if [ "$size" -gt 100000000 ]; then
	echo "AVISO: o APK tem $((size / 1000000)) MB; acima de 100 MB pode não descarregar no telemóvel" >&2
fi
