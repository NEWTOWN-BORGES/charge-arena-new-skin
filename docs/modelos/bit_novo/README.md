# BIT novo: modelo 3D a partir da ficha

O modelo do novo BIT, feito no Blender peça a peça a partir da ficha de personagem do Codex
(`ficha.jpg`). No jogo só entra nas versões exportadas com a marca `bit_novo` (kit
`art/robots/bitnovo.glb`, feito por `tools/blender/bit_novo_jogo.py` com as mesmas peças); o BIT
de sempre não muda.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `ficha.jpg` | A ficha de referência (Codex). |
| `folha.png` | A folha do modelo, no estilo da ficha (cor chapada e traço Freestyle). Tem as quatro vistas, as seis expressões, o antebraço em mão e em canhão, e a mota voadora. |
| `comparacao.jpg` | A ficha e a folha do modelo, lado a lado. |
| `montado.png` | O BIT montado na mota, no estilo da ficha. |
| `estudio-*.jpg` | Renders de estúdio (Cycles): frente, costas, a mota e o BIT montado. |
| `perto.jpg` | Grandes planos dos pormenores: fios, fichas, braçadeiras, anilhas e porcas. |
| `bit_novo.blend` | O modelo para abrir no Blender. Traz o esqueleto na pose da ficha e a mota ao lado. As mãos «aberta» e «guiador» e o canhão estão escondidos, prontos a mostrar. |

## Como se refaz

Tudo sai do script `tools/blender/bit_novo.py` (Python com o módulo `bpy`):

```
python3 tools/blender/bit_novo.py vistas <prefixo>     # frente, lado e costas a 250 px/m, para sobrepor à ficha
python3 tools/blender/bit_novo.py folha <pasta>        # as imagens da folha e a folha montada
python3 tools/blender/bit_novo.py estudio <pasta>      # os renders de estúdio
python3 tools/blender/bit_novo.py perto <pasta>        # os grandes planos dos pormenores
python3 tools/blender/bit_novo.py blend <ficheiro>     # o .blend
```

## Medidas

- **Escala:** o topo da cabeça fica a 2,0 m, a mesma altura do BIT do jogo.
- **Conversão:** a ficha mede 885 px do chão ao topo da cabeça, ou seja, 1 px = 2,26 mm.
- **Verificação:** as vistas ortográficas foram sobrepostas às da ficha e corrigidas peça a peça até as silhuetas baterem.
- **Coordenadas:** as do Godot, como no kit (Y para cima, frente em −Z, direita do robô em +X).
- **Lados:** a câmara redonda está do lado direito da cabeça; as fendas, a antena e o «01» do peito estão do lado esquerdo.

## Pormenores (fios, ligações e anilhas)

Discretos, para manter o ar limpo da ficha: fios pretos com fichas de anel menta, anilhas e porcas
de aço.

- **Fios:** dois no pescoço (atrás, de flange a flange), dois ao lado do fole da cintura, o da
  câmara da cabeça, um nas costas de cada braço, um na fenda de dentro de cada coxa e um nas costas
  de cada canela.
- **Regra dos fios:** cada fio fica todo numa só peça e nunca atravessa uma junta, por isso nada se
  solta quando o esqueleto do .blend ou o jogo mexem o robô. Entram nas peças por fichas ou por
  anilhas de passagem.
- **Eixos:** anilha e porca nos cotovelos, joelhos, tornozelos e ancas; as tampas das ancas e dos
  joelhos são aparafusadas.
- **Pistões:** casquilhos de aço onde entram nas peças e vedantes nas hastes.
- **Parafusos:** sextavados, sobre anilhas.
- **Versões leves do jogo** (`lo_`): sem as anilhas dos parafusos, sem braçadeiras nem
  parafusinhos, e fios com menos lados.
