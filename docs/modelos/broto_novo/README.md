# BROTO novo: o jardineiro baixinho

O BROTO refeito pelas regras de construção do BIT novo (ancas, coxas, joelhos, pés e coluna), mas
com o tamanho e as formas dele: baixinho, redondo e simpático. Tem 1,46 m até ao topo da cabeça; o
BIT novo tem 2,0 m.

Veste o BROTO no jogo só nas versões exportadas com a marca `broto_novo` (hoje, a do S23). Nas outras
fica o BROTO de sempre, e o BROTO difícil não muda.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `hangar.jpg` | O BROTO novo no hangar do jogo: arma, mão e costas. |
| `braco.jpg` | A mão a transformar-se em semeador, por fora e por dentro. |
| `escala.jpg` | O BROTO de sempre, o BROTO novo e o BIT novo à mesma escala. |

## Como se refaz

O modelo sai de `tools/blender/broto_novo.py` e as peças do jogo de `tools/blender/broto_novo_jogo.py`
(Python com o módulo `bpy`):

```
python3 tools/blender/broto_novo.py estudio <pasta>     # frente, três quartos, lado e costas
python3 tools/blender/broto_novo.py arma <pasta>        # o semeador apontado
python3 tools/blender/broto_novo.py lento <pasta>       # os fotogramas da transformação
python3 tools/blender/broto_novo.py escala <pasta>      # ao lado do BROTO de sempre e do BIT novo
python3 tools/blender/broto_novo.py blend <ficheiro>    # o .blend
python3 tools/blender/broto_novo_jogo.py                # art/robots/brotonovo.glb, o rig e as juntas
ROBOS_NOVOS=broto_novo ONLY=3 godot --rendering-driver opengl3 -s tools/render_robot_cards.gd
ROBOS_NOVOS=broto_novo ONLY=3 godot --rendering-driver opengl3 -s tools/render_portraits.gd
```

As duas últimas escrevem por cima das imagens do BROTO de sempre: passam-se para `art/broto_novo/` e
repõem-se as antigas. O `tools/export_apk.sh` vai buscá-las lá.

## Como está feito

- **Cabeça:** a mesma cápsula com as folhas-orelha e o rebento. O visor retangular deu lugar a uns
  óculos arredondados que sorriem, com faces rosadas e seis expressões.
- **Tronco:** saiu do jarro. Visto de lado tem a curva do BIT novo: o peito sai para a frente, a
  cintura recua e vê-se a coluna com vértebras. A barriga é creme, com o «06», e o núcleo tem um
  rebento.
- **Ancas (só dele):** um cálice de flor. Duas sépalas fazem as asas da bacia, um botão fecha a
  frente, e cada perna roda numa rótula de bronze com uma flor de cinco pétalas no eixo.
- **Pernas e pés:** curtas e cheias, com o joelho de eixo e joelheira, o mecanismo do tornozelo e
  umas botas redondas com os dedos articulados.
- **Costas:** o jarro de barro com sete folhas grandes e três margaridas, preso por duas alças.
- **Mãos:** cada falange é uma peça, com o polegar a opor-se aos outros dedos.

## O braço que se transforma

A arma é um **semeador**: a boca é uma margarida de oito pétalas e as sementes entram por um funil.

1. A mão fecha-se em punho e as pétalas do pulso abrem.
2. As duas metades da casca do antebraço afastam-se.
3. As engrenagens rodam o rotor meia volta: a mão entra no antebraço e o cano sai.
4. A casca fecha.
5. O cano estica-se, e o anel corre por ele até à boca.
6. As pétalas abrem em flor e o funil sobe da escotilha.

O regresso à mão faz o mesmo caminho ao contrário.
