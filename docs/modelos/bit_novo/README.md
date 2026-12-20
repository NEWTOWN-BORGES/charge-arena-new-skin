# BIT novo: modelo 3D a partir da ficha

O modelo do novo BIT, feito no Blender peça a peça a partir da ficha de personagem do Codex
(`ficha.jpg`). Por agora só existe no Blender: o BIT do jogo não muda.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `ficha.jpg` | A ficha de referência (Codex). |
| `folha.png` | A folha do modelo, no estilo da ficha (cor chapada e traço Freestyle). Tem as quatro vistas, as seis expressões, o antebraço em mão e em canhão, e a mota voadora. |
| `comparacao.jpg` | A ficha e a folha do modelo, lado a lado. |
| `montado.png` | O BIT montado na mota, no estilo da ficha. |
| `estudio-*.jpg` | Renders de estúdio (Cycles): frente, costas, a mota e o BIT montado. |
| `bit_novo.blend` | O modelo para abrir no Blender. Traz o esqueleto na pose da ficha e a mota ao lado. As mãos «aberta» e «guiador» e o canhão estão escondidos, prontos a mostrar. |

## Como se refaz

Tudo sai do script `tools/blender/bit_novo.py` (Python com o módulo `bpy`):

```
python3 tools/blender/bit_novo.py vistas <prefixo>     # frente, lado e costas a 250 px/m, para sobrepor à ficha
python3 tools/blender/bit_novo.py folha <pasta>        # as imagens da folha e a folha montada
python3 tools/blender/bit_novo.py estudio <pasta>      # os renders de estúdio
python3 tools/blender/bit_novo.py blend <ficheiro>     # o .blend
```

## Medidas

- **Escala:** o topo da cabeça fica a 2,0 m, a mesma altura do BIT do jogo.
- **Conversão:** a ficha mede 885 px do chão ao topo da cabeça, ou seja, 1 px = 2,26 mm.
- **Verificação:** as vistas ortográficas foram sobrepostas às da ficha e corrigidas peça a peça até as silhuetas baterem.
- **Coordenadas:** as do Godot, como no kit (Y para cima, frente em −Z, direita do robô em +X).
- **Lados:** a câmara redonda está do lado direito da cabeça; as fendas, a antena e o «01» do peito estão do lado esquerdo.
