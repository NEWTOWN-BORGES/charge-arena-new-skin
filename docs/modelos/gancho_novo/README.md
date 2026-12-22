# GANCHO novo: o rapaz que sonha ser capitão

O GANCHO refeito com o esqueleto construído pelas regras do BIT novo. Baixinho (1,50 m até à ponta do
gorro), barrigudo e desajeitado: um miúdo que se vestiu de capitão com o que encontrou. Só lhe falta o barco.

Veste o GANCHO no jogo só nas versões exportadas com a marca `gancho_novo` (hoje, a do S23). Nas outras fica o
GANCHO de sempre, e o GANCHO NEGRO não muda em nenhuma.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O modelo no Blender: de frente, a três quartos e de costas. |
| `hangar.jpg` | O GANCHO novo no hangar do jogo: mão, bacamarte, âncora e costas. |
| `braco.jpg` | A mão a transformar-se no bacamarte, passo a passo. |
| `ancora.jpg` | A âncora a sair do bacamarte e a abrir-se. |
| `ultimate.jpg` | Na arena, com a PILHAGEM. |
| `escala.jpg` | Os sete robôs novos à mesma escala. |

## O que ficou do GANCHO de sempre

A cabeça junto ao tronco, com o gorro de lona e o olho único de latão com a luneta; a barriga de barril; as
riscas; as botas de abordagem; a capa rasgada com o gancho; e o bacamarte que deita uma âncora.

## O que é novo

- **Roupa grande demais:** a casaca de capitão com remendos, um botão de cada nação e uma dragona torta; a
  camisola às riscas não chega para tapar a barriga, e a torneira do barril faz de umbigo.
- **Sonhos de capitão:** a bússola ao peito, a espada de pau à cintura com um nó de corda, e às costas a roda do
  leme, a lanterna de bordo e a capa pendurada numa verga, com o gancho pintado à mão.
- **Ancas (só dele):** dois cadernais de madeira, como os que içam as velas, com a roldana, a manilha e o cabo.
- **Mãos:** soltas, pretas com chapas de latão e a rosa dos ventos nas costas, com o polegar à vista.
- **Cara:** a de um olho só (estilo `single` em `robot_face.gdshader`), com as emoções que já tinha.

## O punho que vira bacamarte

1. A mão fecha-se em punho e recolhe.
2. Dois troços de cano de latão deslizam por cima dela e engolem-na.
3. O canhão da manga (o punho dobrado da casaca) vira-se do avesso, chapa a chapa: são seis, e o forro dourado
   de cada uma faz a boca do bacamarte.
4. Os ganchos que serviam de enfeite ficam a sair da boca, como um arpéu, e o cão arma-se.

Na primeira pessoa do Castle Siege vê-se o bacamarte inteiro, sem tapar a mira (`viewmodel` no rig).

## A ultimate: a PILHAGEM

Os dois braços da âncora são as bandas pretas que andam sempre recolhidas ao longo da manga. A haste sai do cano com a coroa, os braços
juntam-se a ela e abrem-se: à frente do bacamarte tem 0,94 m de ponta a ponta. A voar continua a crescer, até
2,5 m no alvo, presa por uma corrente dourada, e volta ao tamanho dela para se recolher. O bacamarte fica no
braço: quem voa é só a âncora (`flyer` no rig, `anchor_shot.gd`). As regras são as de sempre.

No hangar, mostra primeiro a âncora e depois o braço a voltar a ser mão.

## Como se refaz

```
python3 tools/blender/gancho_novo.py estudio <pasta>    # frente, três quartos, lado e costas
python3 tools/blender/gancho_novo.py perto <pasta>      # grandes planos: rosto, peito, ancas, mãos…
python3 tools/blender/gancho_novo.py braco <pasta>      # a transformação
python3 tools/blender/gancho_novo.py ancora <pasta>     # a âncora a sair e a abrir-se
python3 tools/blender/gancho_novo.py escala <pasta>     # ao lado dos outros robôs novos
python3 tools/blender/gancho_novo_jogo.py               # art/robots/ganchonovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/gancho_novo/` e refazem-se com `ROBOS_NOVOS=gancho_novo ONLY=9`
em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.

A proposta alta e magra, que não ficou, está em `docs/modelos/gancho_alto/`.
