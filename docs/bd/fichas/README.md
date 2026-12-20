# Charge Arena · Fichas do piloto

**Fase 1 em revisão.** O BIT segue a versão esguia escolhida para a BD. O AGENTE conserva o desenho inicial. Cada modelo inclui quatro vistas, seis expressões, mãos, arma, paleta e comparação à escala. O [registo da História](../faltas.md) inclui os modelos das duas temporadas, dos fillers e dos bairros.

| Robô | Referência do jogo | Pormenores para conferir |
| --- | --- | --- |
| [BIT](bit.png) | [Cartão do hangar](../../../art/ui/cards/robots/cast_0.png) · `cast[0]` | Antena do lado da lente, «01» à esquerda do peito e atrás da cabeça, tampa verde com aviso amarelo nas costas. |
| [AGENTE](agente.png) | [Identidade da personagem](../../../tools/blender/story_portraits.py) · `STATION_SKIN + 9` | Pala inclinada, pirilampo, ombros arredondados e mochila. Sem boca nem número de piloto. |
| [BATIDA](batida.png) | [Cartão do hangar](../../../art/ui/cards/robots/cast_8.png) · `cast[8]` | Monitor sem boca, touca, estetoscópio, peito em cápsula, traçado cardíaco e dois frascos nas costas. |

## Cores e proporções

As cores de base vêm de [roster.json](../../../art/robots/roster.json). [Robots.colors](../../../scripts/presentation/robots.gd) resolve os campos vazios. O BIT usa o jade `#72DDC6` dos [cartões do hangar](../../../tools/render_robot_cards.gd). O AGENTE usa o azul `#3B6FE0` da variante de estrada 109. A BATIDA mantém o vermelho da carcaça e a luz menta, independentemente da equipa.

A comparação usa a altura total das peças visíveis em repouso, das solas ao ponto mais alto. As medidas vêm dos modelos do jogo abertos no Godot 4.7.2, com a escala aplicada pelo próprio jogo. A medição inclui a antena do BIT, o pirilampo do AGENTE e a touca da BATIDA. As vistas individuais de cada ficha ocupam o espaço de desenho disponível. A comparação entre personagens está na faixa inferior.

| Modelo | Altura no jogo em unidades do Godot | Em relação ao BIT |
| --- | ---: | ---: |
| BIT · `bit2_head` | 2,2509 | 100 % |
| AGENTE · `head_slant` | 2,0620 | 91,6 % |
| BATIDA · `batida13_head` | 1,9014 | 84,5 % |

Os desenhos seguem as escolhas de revisão para a BD. O BIT tem pernas mais compridas e ombros mais estreitos do que no jogo. O AGENTE mantém a cabeça mais pequena e o pirilampo vermelho da primeira proposta. A observação no Godot serviu para comparar alturas e identificar peças. As ilustrações foram desenhadas em 2D, sem sobrepor o traço a imagens do jogo.

## Continuidade

- Em «A MULTA», o BIT conduz com as duas mãos. A mota voadora é uma proposta para a indicação «desligue os propulsores» do [guião](../../../scripts/story/story_script.gd). O AGENTE usa a sirene e mantém a arma recolhida.
- O [mecanismo do BIT](../../../art/robots/rigs.json) fecha a mão direita, recolhe-a, prolonga o cano em duas secções e abre quatro pétalas. A esquerda continua livre. O BIT de série ainda não tem o Raio de Elite.
- A [arma da BATIDA](../../../scripts/progression/skins.gd) é a Seringa de Choque. As mãos em repouso da BATIDA e do AGENTE são propostas de adaptação para a BD. O jogo não especifica a transformação destes dois braços.

## Fichas para rever

![Ficha do BIT com a mota voadora](bit.png)

![Ficha do AGENTE](agente.png)

![Ficha da BATIDA](batida.png)
