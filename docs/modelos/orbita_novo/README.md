# ÓRBITA nova: um fato espacial com um robozinho lá dentro

A ÓRBITA refeita com o esqueleto construído pelas regras do BIT novo. O que se vê é um fato de astronauta a sério
(1,68 m até ao cimo do vidro), cheio, branco e lilás. Quem o conduz vai lá dentro: um robozinho de cara redonda,
astrónoma calculista, que mede tudo e fala em probabilidades.

Veste a ÓRBITA no jogo só nas versões exportadas com a marca `orbita_novo` (hoje, a do S23). Nas outras fica a
ÓRBITA de sempre, e a versão difícil não muda em nenhuma.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O modelo no Blender: de frente, a três quartos e de costas. |
| `hangar.jpg` | A ÓRBITA nova no hangar do jogo: a mão, a meio e a luneta. |
| `ultimate.jpg` | Na arena, com a CHUVA DE METEOROS e o mapa do céu. |

## O fato

- **Capacete:** uma bolha de vidro transparente. No jogo o vidro tem material próprio
  (`shaders/robot_bubble.gdshader`) e não faz sombra nem aparece na silhueta dos cartões bloqueados.
- **Peito:** rijo, com a caixa dos mostradores (o manómetro das probabilidades e um mapa do céu) e os tubos do ar.
- **Vigia da barriga:** por trás do vidro veem-se os pés do robozinho nos pedais.
- **Anel de planeta:** à volta da cintura, graduado e com duas luas. No jogo gira sempre
  (`scripts/presentation/spinner.gd`) e acelera quando lança a ultimate.
- **Costas:** a mochila de oxigénio com um observatório, a parabólica, a antena de Saturno, os mapas do céu
  enrolados e os propulsores.
- **Ancas (só dela):** rolamentos de fato rijo em giroscópio, três aros inclinados, uns dentro dos outros.
- **Luvas e botas lunares**, com a calculadora no pulso esquerdo.

## O robozinho

A cabeça de lua cheia, com o limbo de astrolábio à volta do ecrã, a lua crescente na testa, os auscultadores e a
cauda de cometa. As mãos vão em dois comandos. A cara tem um estilo próprio (`astro` em `robot_face.gdshader`):
olhos de anel, um deles com a mira de medir, com as 16 emoções. A cabeça roda dentro da bolha sem lhe tocar; o teste
confirma-o.

## A luva que vira luneta

1. A mão fecha-se em punho.
2. Roda e dobra-se para trás no pulso, como um trem de aterragem, para dentro de uma barquinha por baixo do braço.
3. As duas abas fecham-se sobre ela.
4. Da boca que ficou livre esticam-se três tubos, um de dentro do outro, a rodar.
5. A mira sobe na calha e a tampa da lente abre-se.

A arma continua a ser a Luneta de Plasma. Na primeira pessoa do Castle Siege vê-se inteira sem tapar a mira
(`viewmodel` no rig).

## A ultimate: a CHUVA DE METEOROS

Antes de as pedras caírem abre-se por cima do campo um mapa do céu, com o limbo graduado, a Ursa Maior, a Cassiopeia
e o Orionte (`scripts/presentation/star_chart.gd`), e o anel da cintura acelera. As regras são as de sempre.

## Como se refaz

```
python3 tools/blender/orbita_novo.py estudio <pasta>    # frente, três quartos, lado e costas
python3 tools/blender/orbita_novo.py perto <pasta>      # grandes planos: cara, peito, ancas, mãos…
python3 tools/blender/orbita_novo.py braco <pasta>      # a transformação
python3 tools/blender/orbita_novo.py escala <pasta>     # ao lado dos outros robôs novos
python3 tools/blender/orbita_novo_jogo.py               # art/robots/orbitanovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/orbita_novo/` e refazem-se com `ROBOS_NOVOS=orbita_novo ONLY=2`
em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.
