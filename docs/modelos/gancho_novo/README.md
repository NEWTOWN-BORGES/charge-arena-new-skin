# GANCHO novo: o rapaz que sonha ser capitão

O GANCHO refeito com o esqueleto construído pelas regras do BIT novo. Baixinho (1,54 m até à ponta do
gorro), barrigudo e desajeitado: um miúdo que se vestiu de capitão com o que encontrou. Só lhe falta o barco.

Veste o GANCHO no jogo só nas versões exportadas com a marca `gancho_novo` (hoje, a do S23). Nas outras fica o
GANCHO de sempre, e o GANCHO NEGRO não muda em nenhuma.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O modelo no Blender: de frente, a três quartos e de costas. |
| `hangar.jpg` | O GANCHO novo no hangar do jogo: a mão, a meio, a âncora e as costas. |
| `braco.jpg` | A mão a transformar-se na âncora, passo a passo. |
| `ultimate.jpg` | Na arena, com a PILHAGEM. |
| `escala.jpg` | Os sete robôs novos à mesma escala. |

## O que ficou do GANCHO de sempre

A cabeça redonda junto ao tronco, com o gorro de lona, igual dos dois lados, o olho único ao meio e a luneta; a barriga de barril; as
riscas; as botas de abordagem; a capa rasgada com o gancho; e a âncora de guerra, a mesma, em pequeno.

## O que é novo

- **Roupa grande demais:** a casaca de capitão com remendos, um botão de cada nação e uma dragona torta; a
  camisola às riscas não chega para tapar a barriga, e a torneira do barril faz de umbigo.
- **Sonhos de capitão:** a bússola ao peito, a espada de pau à cintura com um nó de corda, e às costas a roda do
  leme, a lanterna de bordo e a capa pendurada numa verga, com o gancho pintado à mão.
- **Ancas (só dele):** dois cadernais de madeira, como os que içam as velas, com a roldana, a manilha e o cabo.
- **Mãos:** soltas, pretas com chapas de latão e a rosa dos ventos nas costas, com o polegar à vista.
- **Cara:** a de um olho só (estilo `single` em `robot_face.gdshader`), com as emoções que já tinha.

## A mão que vira âncora

Não há bacamarte: a arma é a âncora de guerra do GANCHO de sempre (`gancho_pirate.py`), com um terço da altura
dele (0,51 m). A ponta de baixo fica pela anca, longe do chão.

1. A mão fecha-se em punho e recolhe para dentro da manga.
2. O canhão da manga (o punho dobrado da casaca) abre-se em seis chapas, como uma flor.
3. A âncora sai fechada lá de dentro, como uma bala, de coroa cravejada para a frente. As duas bandas pretas que
   andam sempre ao longo da manga são os braços dela, e vão atrás.
4. Dá um quarto de volta e abre-se como a antiga: os braços a prumo, a culatra em duas metades a fazer o cepo, a
   haste a esticar-se e as patas a virarem-se.
5. O canhão da manga volta a dobrar-se.

Dispara pela ponta da coroa. Na primeira pessoa do Castle Siege vê-se a âncora inteira, sem tapar a mira
(`viewmodel` no rig).

## A ultimate: a PILHAGEM

É a própria âncora que voa, sempre do mesmo tamanho, presa pela amarra, e volta à mão com o que apanhou
(`anchor_shot.gd`). Antes de a lançar, o molinete por baixo da manga e a roda do leme às costas rodam a dar-lhe
folga. As regras são as de sempre.

## Como se refaz

```
python3 tools/blender/gancho_novo.py estudio <pasta>    # frente, três quartos, lado e costas
python3 tools/blender/gancho_novo.py perto <pasta>      # grandes planos: rosto, peito, ancas, mãos…
python3 tools/blender/gancho_novo.py braco <pasta>      # a transformação
python3 tools/blender/gancho_novo.py escala <pasta>     # ao lado dos outros robôs novos
python3 tools/blender/gancho_novo_jogo.py               # art/robots/ganchonovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/gancho_novo/` e refazem-se com `ROBOS_NOVOS=gancho_novo ONLY=9`
em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.

A proposta alta e magra, que não ficou, está em `docs/modelos/gancho_alto/`.
