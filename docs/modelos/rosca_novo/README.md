# ROSCA novo: o velho engenheiro da oficina

O ROSCA refeito pelas regras de construção do BIT novo, com o tamanho e o feitio dele: velho, rezingão
e sabichão, mas boa pessoa. Tem 1,88 m com o capacete, quase a altura do BIT novo (2,0 m) e bem mais
do que o BROTO novo (1,46 m).

Veste o ROSCA no jogo só nas versões exportadas com a marca `rosca_novo` (hoje, a do S23). Nas outras
fica o ROSCA de sempre, e o ROSCA TURBO não muda.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `hangar.jpg` | O ROSCA novo no hangar do jogo: minigun, lado e costas. |
| `braco.jpg` | A mão a transformar-se na minigun, passo a passo. |
| `escala.jpg` | O BROTO novo, o ROSCA novo e o BIT novo à mesma escala. |
| `sentinela.jpg` | A ultimate: a sentinela de minigun, e a desdobrar-se na arena. |

## Como está feito

- **Cabeça:** capacete de obra com lanterna, fio e bateria; óculos redondos de avô com uma lupa de
  relojoeiro; sobrancelhas carregadas e bigode de escova de aço; o nariz é uma porca cega. O ecrã são
  as duas lentes, com os olhos a meia pálpebra (estilo `grandpa` em `robot_face.gdshader`).
- **Tronco:** curvado. Visto de lado, as costas fazem corcunda, os rins recuam, a barriga enche o
  fato-macaco e a cabeça vai para a frente. No peito tem o relógio de bolso da Oficina do Relógio.
- **Roscas:** o pescoço é um parafuso, as vértebras são porcas enfiadas num varão e os braços e as
  canelas têm varões roscados com porcas.
- **Ancas (só dele):** uma porca-mestra atravessada por um parafuso, com porcas-castelo e troço nas
  pontas; as coxas penduram-se nele por molas.
- **Adereços:** cinto de ferramentas (fita métrica, chaves, martelo, porcas e a caneca do café), chave
  inglesa na mão esquerda, tubo das plantas e uma sentinela dobrada às costas, com a segunda minigun.
- **Botas:** de couro, com biqueira de aço, atacadores e sola de rastos.

## A mão que vira minigun

1. A mão fecha-se em punho.
2. As três cascas do antebraço afastam-se e a porca do pulso abre-se em seis cunhas.
3. A mão recolhe para dentro do antebraço.
4. Os seis canos avançam a rodar, como um parafuso.
5. Juntam-se, e as cunhas fecham atrás deles.
6. As cascas fecham e a boca estica-se. A cada tiro, os canos rodam.

## A ultimate: as SENTINELAS

As sentinelas que ele monta no chão são miniguns iguais à que leva às costas: três pernas com varões
roscados, uma cremalheira que roda o corpo para o alvo, a caixa azul com a faixa de perigo e a cor da
equipa, o tambor dos rebites e uma cabecinha com o capacete do mestre. Chegam dobradas: as pernas abrem
e levantam-na, os seis canos descem e começam a rodar. Rodam outra vez a cada tiro. Valem na arena
(duas) e no Castle Siege (três).

## Como se refaz

```
python3 tools/blender/rosca_novo.py estudio <pasta>     # frente, três quartos, lado e costas
python3 tools/blender/rosca_novo.py braco <pasta>       # a transformação
python3 tools/blender/rosca_novo.py escala <pasta>      # ao lado do BROTO novo e do BIT novo
python3 tools/blender/rosca_novo.py sentinela <pasta>   # a ultimate
python3 tools/blender/rosca_novo_jogo.py                # art/robots/roscanovo.glb, o rig e as juntas
```

A receita comum aos robôs novos (a pose do jogo, o rig e a escrita dos ficheiros) está em
`tools/blender/robo_novo_jogo.py`.
