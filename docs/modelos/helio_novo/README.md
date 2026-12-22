# HÉLIO novo e HÉLIO POENTE: o cavaleiro do sol e o anjo caído

O HÉLIO é o campeão da Taça e o líder da equipa Raio Solar; foi ele que ensinou o BIT e o MAGNUS. É o mais alto de todos:
2,15 m até ao alto do elmo e 2,41 m com a auréola. Esguio, de ombros largos e cintura fina.

São duas versões do mesmo corpo:

- **HÉLIO** (10): marfim, ouro e esmalte azul. Um herói respeitado, e um amigo.
- **HÉLIO POENTE** (21), o corrompido, da história difícil: vermelho de poente, ouro queimado e obsidiana.

Vestem-se os dois com a marca de exportação `helio_novo` (hoje, a do S23). Nas outras versões ficam os de sempre.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O HÉLIO no Blender: em guarda, a três quartos e de costas. |
| `poente.jpg` | O POENTE nas mesmas vistas. |
| `hangar.jpg` | Os dois no hangar do jogo, com a espada feita e com a mão. |

## O que cada um traz

| | HÉLIO | HÉLIO POENTE |
|---|---|---|
| Elmo | Diadema com a gema do sol, louros de campeão, penacho azul de comandante | Coroa de labaredas, penacho de fogo, dois chifres de cada lado |
| Cara (`hero` / `dusk`) | Os olhos de sempre, dois sóis com o seu aro, debaixo do sobrolho em V | O sol a pôr-se: meios discos cortados pelo sobrolho, com a pupila em fenda |
| Auréola | Um aro de luz com raios de ouro a toda a volta, a flutuar e a rodar atrás da cabeça | Partida, torta por cima da cabeça, com um bocado caído |
| Peito | O sol da equipa e os raios de ouro no esmalte azul | Um buraco negro, e a luz a sair pelas rachas |
| Asas | De anjo: ouro, marfim e penas azuis debruadas | Queimadas, com a nervura em brasa |
| Costas | A roda do sol e duas reservas de luz | O sol negro, com 1,5 m de ponta a ponta |
| Ombro esquerdo | O sol a nascer no esmalte | Cristais da singularidade |
| Escudo | Um brasão com o sol ao meio | A rodela do poente, com meio sol a afundar-se |

**Ancas (só dele):** dois relógios de sol, com as horas em ouro e o ponteiro a fazer sombra.

## A mão que vira espada

1. O punho fecha-se e recolhe para dentro da manga.
2. A lâmina, que vinha deitada no antebraço, abre-se em duas como uma tesoura: uma metade dá a volta por cima, a outra
   por baixo, e fecham-se à frente.
3. O eixo corre para o meio e a ponta de luz sai de entre as duas metades.
4. Os oito raios do punho, que vinham deitados, abrem-se em sol e fazem a guarda.

No POENTE é a Lança do Poente: a mesma mecânica, com a lâmina em chama.

## As asas e o sol negro

As asas são nós do rig (`wing` e `quill`), que `scripts/presentation/wings.gd` anima: respiram em repouso, levantam-se
em guarda e abrem-se em leque, pena a pena, enquanto o RAIO SOLAR carrega e dispara. No POENTE, as labaredas do sol negro
andam sempre à roda (`spin`) e disparam a girar com a ultimate. No HÉLIO rodam a auréola e a roda do sol das costas, e é a
roda que dispara. A auréola partida do POENTE não roda.

## Como se refaz

```
python3 tools/blender/helio_novo.py estudio <pasta>     # o HÉLIO (e perto, braco, acao)
python3 tools/blender/helio_poente.py estudio <pasta>   # o corrompido
python3 tools/blender/helio_novo_jogo.py                # art/robots/helionovo.glb, os rigs e as juntas dos dois
```

As entradas `helio_novo` e `helio_poente` têm de estar no `roster.json` antes da exportação: é por elas que o kit sabe que
pernas cortar nas juntas. Os cartões e retratos estão em `art/helio_novo/` e refazem-se com
`ROBOS_NOVOS=helio_novo ONLY=10,21` em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é
`tests/regression/test_robos_novos.gd`.
