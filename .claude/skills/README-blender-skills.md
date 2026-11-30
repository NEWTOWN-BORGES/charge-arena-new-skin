# Skills de Blender (de terceiros)

`blender-film`, `blender-forest` e `blender-car-film` vêm de
https://github.com/mromidev/claude-blender-skills (commit 567116b), licença MIT (o `LICENSE` está
em cada pasta). Copiadas sem alterações.

Revistas antes de instalar:
- `tools/bridge.py` abre um servidor só em 127.0.0.1:9876 dentro do Blender e corre o Python que lhe
  mandam (é assim que o Claude controla um Blender aberto no PC). Só arranca se o correres no Blender.
- `scripts/dl_ph.py` descarrega texturas e modelos da Poly Haven (CC0); `scripts/gen_sfx.py` usa a
  API da ElevenLabs com a tua própria chave (`ELEVENLABS_API_KEY`). Mais nada vai à rede.
- Os `.ps1` são para Windows: manter o PC acordado durante um render e desligar o ecrã.
- Só apagam ficheiros de render vazios (para retomar) e objetos dentro das cenas do Blender.
