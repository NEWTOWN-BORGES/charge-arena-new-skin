# FAÍSCA nova: o caçador de tempestades com hábitos de ninja

O FAÍSCA refeito com as juntas, a altura e as proporções do BIT novo (2,06 m até ao capuz, 2,20 m com a antena).
Primeiro é uma máquina: vê-se a armação de aço, a coluna de blocos, os atuadores, os eixos sextavados e os cabos.
Por cima anda uma roupa de ninja feita de chapas direitas, grande demais para ele, presa por espaçadores. Nada nele é
redondo.

Veste o FAÍSCA no jogo só nas versões exportadas com a marca `faisca_novo` (hoje, a do S23). Nas outras fica o
FAÍSCA de sempre, e a versão difícil não muda em nenhuma.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O modelo no Blender: em corrida com a besta, de frente, de lado e de costas. |
| `hangar.jpg` | No hangar do jogo, da mão à Besta de Relâmpagos. |
| `ultimate.jpg` | Na arena, a TROVOADA a carregar e os raios a cair. |

## O robô

- **Cabeça:** uma cunha baixa com capuz de chapa, a fita da testa com a placa de aço e a máscara articulada. A cara é
  uma faixa de ecrã dobrada, com um estilo próprio (`ninja` em `robot_face.gdshader`): dois olhos direitos e
  inclinados, sem boca, que a máscara tapa. De vez em quando salta uma faísca de um olho para o outro. Tem as 16
  emoções.
- **Crista elétrica:** do capuz quase até às costas. Anda com a cabeça.
- **Os seis tambores do trovão:** flutuam atrás dele, como os de Raijin, sem nada que os segure. Só os raios saltam de
  um para o outro.
- **Roupa:** o quimono cruzado, a esquerda por cima da direita, as mangas e as calças largas, as caneleiras atadas e as
  botas de dedo partido.
- **Ancas (só dele):** dois leques de guerra de cinco varetas de aço.
- **Adereços:** o lenço amarelo de elos, o sabre às costas, que lhe serve de para-raios, a lanterna com um relâmpago
  preso e as três facas em forma de raio.

## A mão que vira besta

O antebraço é um canivete de borboleta.

1. A mão fecha-se em punho.
2. A lâmina do meio dá meia volta entre as duas guardas e leva a mão para trás.
3. A besta, que vinha dobrada junto ao cotovelo, fica à frente: abrem-se os braços e desdobram-se as pontas.
4. O cano avança e salta a corda, que é um arco elétrico, com a seta de luz.

## O que mexe sozinho

- **Eletricidade** (papel `spark` do kit): a crista, os raios e as peles acesas dos tambores têm material próprio
  (`shaders/robot_spark.gdshader`), que treme e cintila. É luz: não faz sombra e não aparece na silhueta dos cartões
  bloqueados.
- **Tambores** (`float` no rig, `scripts/presentation/floater.gd`): sobem e descem devagar, cada um ao seu passo, e
  atrasam-se até 9 cm quando ele se mexe.

## A ultimate: a TROVOADA

Nos 2 segundos em que carrega, os tambores acendem-se um a um e a crista cresce de luz. Quando cai, batem os seis, e
depois cada raio é uma batida num tambor. É igual na arena e no Castle Siege, e as regras são as de sempre.

## Como se refaz

```
python3 tools/blender/faisca_novo.py estudio <pasta>    # frente, três quartos, lado e costas
python3 tools/blender/faisca_novo.py perto <pasta>      # grandes planos: cara, peito, ancas, mãos…
python3 tools/blender/faisca_novo.py braco <pasta>      # a transformação
python3 tools/blender/faisca_novo.py acao <pasta>       # em corrida, com a besta
python3 tools/blender/faisca_novo.py escala <pasta>     # ao lado dos outros robôs novos
python3 tools/blender/faisca_novo_jogo.py               # art/robots/faiscanovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/faisca_novo/` e refazem-se com `ROBOS_NOVOS=faisca_novo ONLY=7`
em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.
