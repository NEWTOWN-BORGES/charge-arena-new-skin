# ECLIPSE novo: o grande vilão

Foi ele que abriu a anomalia no mapa e que corrompeu os outros pilotos. É o rival direto do HÉLIO, e o contrário dele em
tudo: tem a mesma altura, mas é negro, prata e violeta onde o outro é marfim, ouro e azul. Ninguém sabe o seu passado, e
nunca sorri. Mede 2,15 m até ao alto do elmo e 2,52 m com os cornos.

Veste-se com a marca de exportação `eclipse_novo` (hoje, a do S23). Nas outras versões fica o de sempre, e o ECLIPSE
RUBRO, da história difícil, ainda não mudou.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O modelo no Blender: em guarda, a três quartos, de costas e a cara. |
| `hangar.jpg` | No hangar do jogo: com a espada feita, com as lascas a voar e com a mão. |
| `onda.jpg` | A onda de choque na arena, ao retardador. |
| `rubro.jpg` | A proposta do ECLIPSE RUBRO: com a foice, a três quartos, de costas e a cara. |

## O que ele conta

| Peça | O que quer dizer |
|---|---|
| Singularidade a pairar na garra esquerda | É a anomalia do mapa em ponto pequeno, com os seus anéis e as suas pedras |
| Dez lâminas de obsidiana a flutuar atrás dos ombros, num anel de luz | À volta dele nada pesa, como na cratera |
| Coroa de prata com a lua, a pairar à frente do pano da capa | O sinal dele, onde o HÉLIO tem a roda do sol |
| Cornos em lua à volta de um disco negro | O sol do HÉLIO, apagado |
| Buraco no peito, com dentes para dentro | O sítio de onde a singularidade saiu |
| Só a espinha por baixo das costelas, com luz entre as vértebras | O que resta de quem ele era |
| Chapa do número, raspada | O passado que ninguém sabe |
| Três chaves ao cinto | As dos cadeados do MAGNUS |

**Ancas (só dele):** uma esfera negra a pairar dentro de uma lua de prata, sem lhe tocar.

**Os círculos das costas rodam sempre:** o anel de luz das lâminas, com as suas três pedras, anda para um lado, e a coroa da
capa para o outro (`spin` no rig).

**Cara (`void`):** uma fresta em V numa máscara fechada, com duas lascas de luz vermelha. Em todas as emoções os olhos só
se estreitam, se acendem, falham ou se apagam; onde os outros mostram um coração ou uma estrela, ele mostra um sol negro.

## A mão que vira espada

1. O punho fecha-se e recolhe para dentro do antebraço.
2. A manga abre-se em duas luas de prata, que fazem a guarda.
3. As cinco lascas de obsidiana, que andavam agarradas ao antebraço sem lhe tocar, voam para a frente uma a uma, a crescer.
4. Encaixam-se em espiral, como se a singularidade tivesse torcido a lâmina, e um feixe violeta prende-as umas às outras:
   a Espada do Eclipse, partida, com a luz nas fendas e a correr pelos dois gumes.

## A ultimate: a onda de choque

1. **Chama:** as lâminas repartem-se pelo anel todo e fazem uma coroa negra a girar, e o vazio cresce-lhe na garra.
2. **Puxa:** as ondas fecham-se sobre ele e arrastam tudo. A singularidade já não está na mão, e a coroa aperta-se.
3. **Larga a onda de choque:** uma muralha de escuridão com a crista rasgada e acesa corre a arena toda, com outra mais
   baixa logo atrás e o chão a estalar por baixo. As dez lâminas vão na frente, de pé como barbatanas.
4. **Volta:** as lâminas formam-se outra vez às costas dele, uma a uma, e o vazio volta à garra.

É violeta, como a anomalia do mapa. O dano e as regras são os de sempre. No Castle Siege acaba da mesma maneira: a onda
corre o mapa e rebenta na fachada do castelo inimigo quando lá chega.

As lâminas são de `scripts/presentation/shards.gd` (os nós `shards` e `shard` do rig), a onda é `void_wave` em
`arena_view.gd` e o desenho dela está em `shaders/void_wave.gdshader`.

## Na história

Na Temporada 2 é ele que está por trás de tudo: na final da primeira Taça deixou o HÉLIO engolir a singularidade de
propósito, porque ela precisava de uma casa.

## O corrompido: ECLIPSE RUBRO (proposta)

`rubro.jpg` mostra o da história difícil, que ainda não está no jogo. É o mesmo esqueleto com mais corpo (ombros, peito, braços
e coxas), em vermelho-sangue e osso, com os olhos em branco. A singularidade rebentou-lhe o peito e ficou lá dentro, os
cornos têm espinhos e mais dois de touro, a lua é de sangue, a capa arde em cinco tiras e às costas leva um sol negro com
labaredas. A espada é a Foice do Eclipse: três lascas fazem o cabo em espiral e duas a lâmina curva. Refaz-se com
`python3 tools/blender/eclipse_rubro.py estudio <pasta>`.

## Como se refaz

```
python3 tools/blender/eclipse_novo.py estudio <pasta>   # (e perto, braco, acao)
python3 tools/blender/eclipse_novo.py espada <pasta>    # os fotogramas do filme da espada, a 24 por segundo
python3 tools/blender/eclipse_novo_jogo.py              # art/robots/eclipsenovo.glb, o rig e as juntas
```

A entrada `eclipse_novo` tem de estar no `roster.json` antes da exportação: é por ela que o kit sabe que pernas cortar nas
juntas. Os cartões e retratos estão em `art/eclipse_novo/` e refazem-se com `ROBOS_NOVOS=eclipse_novo ONLY=5` em
`tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.
