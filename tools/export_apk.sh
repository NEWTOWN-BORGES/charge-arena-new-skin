#!/usr/bin/env bash
# Exporta um APK de teste a partir do commit atual, sem mexer na pasta do projeto.
#
# Uso: tools/export_apk.sh <saida.apk> [pacote] [nome da app] [versão] [features]
#   pacote     por omissão org.chargearena.teste (instala-se ao lado das outras versões)
#   nome       por omissão "Charge Arena Teste"
#   versão     por omissão o hash curto do commit
#   features   por omissão nenhuma; "open_test" faz a versão LAB (tudo desbloqueado)
#              "open_test,story_lab,redmi15c" abre a leitura por capítulos sem combates.
#   ícone      por omissão "broto"; usa art/icon/<ícone>_icon.png, _foreground e _background
#   arq        por omissão "arm64" (arm64-v8a); "arm32" faz o APK para telemóveis com Android
#              de 32 bits (armeabi-v7a), como os Android Go (ex.: Redmi A3); "all" leva os dois
#              (a versão para a loja: tools/build_aab.sh)
#
# Um APK de teste (open_test) com versão a.b.c leva um número interno que sobe com ela: o telemóvel
# recusa trocar o mais novo por um antigo.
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
icon="${6:-broto}"
arch="${7:-arm64}"
keystore="${HOME}/.local/share/godot/keystores/debug.keystore"

work="$(mktemp -d)"
trap 'rm -r "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"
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
# Os modos de 3 e de 5 contra 5 (Castle Siege, NEXUS) saíram do jogo e ficam de fora dos APKs; só a sala de
# treino (marca "treino") ainda os usa.
if "treino" in features.split(","):
    siege = "scenes/castle_siege/*,scripts/castle_siege/*,art/castle_siege/*,art/worlds/siege_*,assets/nexus/*,audio/sfx/siege/*,audio/sfx/kenney/*,art/ui/treino/sala_siege.jpg,scripts/ui/training_menu.gd,shaders/siege_*,"
    assert siege in head, "exclude_filter"
    head = head.replace(siege, "", 1).replace('include_filter="', 'include_filter="assets/nexus/nexus_layout.json,', 1)
# A demonstração do duelo em 1.ª pessoa (marca "fps_demo") abre logo nele e só leva o que é dele.
if "fps_demo" in features.split(","):
    fora = "art/story/*,art/arenas/*,art/cenarios/*,art/voltara/*,art/worlds/*,art/ui/mapas/*,art/ui/maps/*,art/ui/entrada/*,art/ui/ranked/*,art/bd/*,audio/music*,audio/polished/*,audio/bots/*,audio/arenas/*,scenes/main.tscn,"
    head, n = re.subn(r'exclude_filter="', 'exclude_filter="' + fora, head, count=1)
    assert n == 1, "exclude_filter"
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
elif "open_test" in features.split(",") and re.fullmatch(r"\d+\.\d+\.\d+", version):
    # Os APKs de teste com versão a.b.c: o número interno sobe com ela, para o Android nunca deixar um
    # ficheiro antigo ficar por cima de um mais novo.
    a, b, c = map(int, version.split("."))
    put("version/code", str(a * 1000000 + b * 1000 + c))
# A versão que o jogo mostra ao abrir (e, nas de teste, no menu inicial).
project = os.path.join(os.path.dirname(path), "project.godot")
settings = open(project).read()
settings, count = re.subn(r"^\[application\]\n", lambda m: m.group(0) + f'\nconfig/version="{version}"\n', settings, count=1, flags=re.M)
assert count == 1, "project.godot"
if "fps_demo" in features.split(","):
    settings, count = re.subn(r'^run/main_scene=.*$', 'run/main_scene="res://scenes/fps_duel.tscn"', settings, count=1, flags=re.M)
    assert count == 1, "main_scene"
open(project, "w").write(settings)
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
# As versões com robôs novos (marcas "bit_novo", "broto_novo"…): os cartões e os retratos deles vêm
# de art/<marca>/, por cima dos originais, só na cópia temporária. Os outros APKs não mudam.
for mark in ${features//,/ }; do
	if [[ "$mark" == *_novo ]] && [ -d "$work/art/$mark" ]; then
		cp "$work/art/$mark"/cards/*.png "$work"/art/ui/cards/robots/
		cp "$work/art/$mark"/portraits/*.png "$work"/art/robots/portraits/
	fi
done
# Com os doze robôs novos, os do desenho antigo já não aparecem: as peças, as imagens e as miniaturas deles
# ficam de fora (tools/slim_build.py), só na cópia temporária. A sala de treino e as versões sem as marcas
# levam tudo.
novos=0
for mark in bit salvo orbita broto bigorna eclipse rosca faisca batida gancho helio magnus; do
	[[ ",$features," == *",${mark}_novo,"* ]] && novos=$((novos + 1))
done
if [ "$novos" = 12 ] && [[ ",$features," != *",treino,"* ]]; then
	python3 "$root/tools/slim_build.py" "$work"
fi
# The first import of a fresh copy now and then crashes on the way out; a second pass
# picks up where it stopped.
# A versão do Samsung A15: o campo de cada arena já pintado (tools/a15/cozer_campo.gd) e as peças dos robôs com menos triângulos,
# para quando se veem de longe; estas fazem-se aqui, com as peças que vão mesmo no APK.
if [[ ",$features," == *",a15,"* ]]; then
	# O navio da LUTA: a luz cozida e as nuvens com metade do lado (no ecrã dele não se nota).
	sed -i 's|^process/size_limit=0$|process/size_limit=2048|' "$work"/art/fight/navio.jpg.import "$work"/art/fight/navio_nuvens.png.import
	mkdir -p "$work/art/arenas/leve"
	cp "$work"/tools/a15/campo/* "$work/art/arenas/leve/"
fi
(cd "$work" && godot --headless --editor --import) || (cd "$work" && godot --headless --editor --import)
if [[ ",$features," == *",a15,"* ]]; then
	(cd "$work" && godot --headless --path . -s tools/a15/aligeirar.gd)
	[ -f "$work/art/robots/leve/bitnovo.res" ] || { echo "ERRO: faltam as peças leves dos robôs" >&2; exit 1; }
	(cd "$work" && godot --headless --editor --import)
fi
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
