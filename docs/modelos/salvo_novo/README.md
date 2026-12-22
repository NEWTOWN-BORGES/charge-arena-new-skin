# SALVO novo: o sargento artilheiro

O SALVO de sempre com o esqueleto construído pelas regras do BIT novo: velho, amolgado e remendado, mas
ainda dá cartas. Baixo e largo (1,67 m até ao capacete), com a cabeça enterrada entre os ombros.

Veste o SALVO no jogo só nas versões exportadas com a marca `salvo_novo` (hoje, a do S23). Nas outras fica o
SALVO de sempre, e o SALVO BLINDADO não muda em nenhuma.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `hangar.jpg` | O SALVO novo no hangar do jogo: mão, metralhadora com o casulo aberto, lado e costas. |
| `braco.jpg` | A mão a transformar-se na metralhadora, passo a passo. |
| `casulo.jpg` | A ultimate: o segundo casulo a subir das costas e a deitar-se por cima do primeiro. |
| `arena.jpg` | Na arena, pronto para a rajada. |
| `escala.jpg` | Os cinco robôs novos à mesma escala. |

## O que ficou do SALVO de sempre

O peito é o tambor deitado, com os topos pretos e o aro cor de areia; a cabeça é a caixa blindada, com a
marca da unidade; no ombro direito leva o casulo de quatro bocas e no esquerdo a ombreira em meia calote; às
costas o rádio, a antena, a pá, o bidão, o rolo e os dois escapes; à frente, os elos de lagarta de reserva.

## O que é novo

- **Cara:** a fresta de um tanque, com dois olhos cansados, e o altifalante por boca (estilo `veteran` em
  `robot_face.gdshader`: cada emoção desenha os olhos na fresta e a boca no altifalante).
- **Capacete** com rede, a marca, uma bala e uma carta na cinta, e o furo de um tiro antigo.
- **Peito:** óculo da caldeira, medalhas e fitas, o «02», remendos soldados e ferrugem.
- **Ancas (só dele):** as rodas de raios de um canhão de campanha, com os feixes de molas de lâminas; à
  frente, a lanterna de guerra. À cintura, a cinta de balas, dois bolsos e o cantil.
- **Braços:** cubos de roda de lagarta nas juntas, amortecedores, divisas de sargento e, no antebraço
  esquerdo, outro tambor com o relógio de trincheira.
- **Pernas:** mola de lâminas na coxa, joelheiras de lona, polainas e botas com sapatas de lagarta. A canela
  esquerda é um remendo de campanha: tubo de aço, talas e ligadura.

## A mão que vira metralhadora

1. A mão fecha-se e dobra-se para baixo do antebraço.
2. A porta da culatra abre-se para o lado.
3. O cano estica-se em três troços: a camisa furada, o cano e o quebra-chamas.
4. As chapas dos lados do antebraço abrem-se em escudo, como numa peça de campanha.
5. O tambor das munições sobe, roda e tranca; a mira levanta-se e a alavanca arma.

Na primeira pessoa do Castle Siege o braço vê-se mais pequeno e à frente (`viewmodel` no rig), para o escudo
não tapar a mira.

## A ultimate: a rajada

Em repouso, o segundo casulo está em pé atrás do ombro. Na rajada sobe por duas calhas, deita-se por cima do
primeiro, os dois inclinam-se para o céu e as pontas dos oito mísseis saem. As regras e o número de mísseis
que se disparam são os de sempre.

## Como se refaz

```
python3 tools/blender/salvo_novo.py estudio <pasta>     # frente, três quartos, lado e costas
python3 tools/blender/salvo_novo.py braco <pasta>       # a transformação
python3 tools/blender/salvo_novo.py casulo <pasta>      # a ultimate
python3 tools/blender/salvo_novo.py escala <pasta>      # ao lado dos outros robôs novos
python3 tools/blender/salvo_novo_jogo.py                # art/robots/salvonovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/salvo_novo/` e refazem-se com `ROBOS_NOVOS=salvo_novo ONLY=1`
em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.
