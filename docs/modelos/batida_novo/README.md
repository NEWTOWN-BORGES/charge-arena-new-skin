# BATIDA nova: a médica atenciosa

A médica do circuito e amiga do BIT, com o esqueleto construído pelas regras dele. Esguia (1,69 m, mais a
bandelete), de costas direitas e rosto meigo.

Veste a BATIDA no jogo só nas versões exportadas com a marca `batida_novo` (hoje, a do S23). Nas outras fica a
BATIDA de sempre, e a BATIDA NEON não muda em nenhuma.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O modelo no Blender: de frente, a três quartos, o rosto e as duas mãos. |
| `hangar.jpg` | A BATIDA nova no hangar do jogo: mão, seringa, lado e costas. |
| `braco.jpg` | A mão a transformar-se na Seringa de Choque, passo a passo. |
| `ultimate.jpg` | Na arena, com a SOBRECARGA. |
| `escala.jpg` | Os seis robôs novos à mesma escala. |

## O que ficou da BATIDA de sempre

O vermelho, o branco e o verde-água; o tronco em cápsula de comprimido, com a cruz e a linha do batimento; o
estetoscópio; a mochila médica com os dois frascos acesos; e a seringa gigante.

## O que é novo

- **Cabeça:** redonda, com o visor em forma de coração, o cabelo vermelho de madeixas apanhado num carrapito
  (preso com um termómetro) e os auriculares com a cruz. O pescoço é fino, de quatro vértebras.
- **Bandelete de médica:** larga e branca, debruada a vermelho, de trás de uma orelha à outra, com a cruz à
  frente e o espelho redondo dos médicos na sua rótula.
- **Cara:** olhos grandes com pestanas, sobrancelhas meigas e faces coradas (estilo `doctor` em
  `robot_face.gdshader`). Desmaiada ou assustada, a boca é a linha do batimento.
- **Roupa:** a bata branca aberta, com lapelas, crachá e canetas, e um ursinho no bolso; a braçadeira da tensão
  no braço esquerdo e ténis de quem passa o dia de pé.
- **Ancas (só dela):** duas próteses da anca, como no corpo humano: a bola de titânio na taça, o colo inclinado
  e a haste. Veem-se nas aberturas da bata.
- **Mãos:** luvas de exame, com o polegar à vista de quem está à frente. A esquerda segura a prancheta dos
  doentes pela mola, com o polegar por cima e os dedos por trás.

## A mão que vira seringa

1. A mão fecha-se em punho e roda.
2. Parte-se ao meio: cada metade, com os seus dois dedos, abre para um lado e fazem as asas da seringa.
3. O antebraço abre-se como uma mala de primeiros socorros.
4. A ampola acesa avança entre as asas, com os dois elétrodos do choque.
5. A agulha sai e a mala fica entreaberta.

Na primeira pessoa do Castle Siege vê-se a seringa inteira, sem tapar a mira (`viewmodel` no rig).

## A ultimate: a SOBRECARGA

Uma dose de adrenalina: dois anéis a compasso, a linha do batimento do coração a correr à volta dela, numa
fita de luz, e cruzes a subir. As regras são as de sempre.

## Como se refaz

```
python3 tools/blender/batida_novo.py estudio <pasta>    # frente, três quartos, lado e costas
python3 tools/blender/batida_novo.py perto <pasta>      # grandes planos: rosto, nuca, ancas, mãos…
python3 tools/blender/batida_novo.py braco <pasta>      # a transformação
python3 tools/blender/batida_novo.py escala <pasta>     # ao lado dos outros robôs novos
python3 tools/blender/batida_novo_jogo.py               # art/robots/batidanovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/batida_novo/` e refazem-se com `ROBOS_NOVOS=batida_novo ONLY=8`
em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.
