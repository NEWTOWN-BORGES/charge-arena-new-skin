# Charge Arena · Fichas do piloto

**Fase 1 em revisão.** Cada modelo inclui quatro vistas, seis expressões, mãos, arma, paleta e comparação à escala. O [registo da História](../faltas.md) inclui os modelos das duas temporadas, dos fillers e dos bairros.

| Robô | Referência do jogo | Pormenores para conferir |
| --- | --- | --- |
| [BIT](bit.png) | [Cartão do hangar](../../../art/ui/cards/robots/cast_0.png) · `cast[0]` | Antena única, sorriso no ecrã, «01» à esquerda do BIT, núcleo central e cintura em fole. |
| [AGENTE](agente.png) | [Identidade da personagem](../../../tools/blender/story_portraits.py) · `STATION_SKIN + 9` | Pala inclinada, pirilampo, ombros arredondados e mochila. Sem boca nem número de piloto. |
| [BATIDA](batida.png) | [Cartão do hangar](../../../art/ui/cards/robots/cast_8.png) · `cast[8]` | Monitor sem boca, touca, estetoscópio, peito em cápsula, traçado cardíaco e dois frascos nas costas. |

## Cores e proporções

As cores de base vêm de [roster.json](../../../art/robots/roster.json). [Robots.colors](../../../scripts/presentation/robots.gd) resolve os campos vazios. O BIT usa o jade `#72DDC6` dos [cartões do hangar](../../../tools/render_robot_cards.gd). O AGENTE usa o azul `#3B6FE0` da variante de estrada 109. A BATIDA mantém o vermelho da carcaça e a luz menta, independentemente da equipa.

A altura de referência mede-se da sola ao topo da caixa da cabeça, antes dos acessórios. O valor vem de `heads[parts.head].top × scale[1]`. A antena, o pirilampo e a touca ficam acima dessa linha.

| Modelo | Altura de referência | Em relação ao BIT | Proporção do ecrã |
| --- | ---: | ---: | ---: |
| BIT · `bit2_head` | 2,015 | 100 % | 2,316 ∶ 1 |
| AGENTE · `head_slant` | 1,840 | 91,3 % | 1,619 ∶ 1 |
| BATIDA · `batida13_head` | 1,9206 | 95,3 % | 1,765 ∶ 1 |

## Continuidade

- Em «A MULTA», o BIT conduz com as duas mãos. A mota voadora é uma proposta para a indicação «desligue os propulsores» do [guião](../../../scripts/story/story_script.gd). O AGENTE usa a sirene e mantém a arma recolhida.
- O [mecanismo do BIT](../../../art/robots/rigs.json) fecha a mão direita, recolhe-a, prolonga o cano em duas secções e abre quatro pétalas. A esquerda continua livre. O BIT de série ainda não tem o Raio de Elite.
- A [arma da BATIDA](../../../scripts/progression/skins.gd) é a Seringa de Choque. As mãos em repouso da BATIDA e do AGENTE são propostas de adaptação para a BD. O jogo não especifica a transformação destes dois braços.

## Fichas para rever

![Ficha de BIT e a mota voadora](bit.png)

![Ficha de AGENTE](agente.png)

![Ficha de BATIDA](batida.png)
