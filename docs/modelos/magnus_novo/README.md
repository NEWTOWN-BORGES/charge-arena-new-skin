# MAGNUS novo e MAGNUS IMPERADOR: o vilão que já foi herói

O MAGNUS era da equipa Raio Solar, o braço direito do HÉLIO. O ECLIPSE corrompeu-o, fechou-o numa armadura preta e
apagou-lhe a memória. É o mais forte e o mais robusto de todos: 1,72 m até ao alto do elmo (1,94 m com a auréola) e
1,6 m de largura.

São duas versões do mesmo corpo:

- **MAGNUS** (11), o corrompido, é o que se vê na história normal.
- **MAGNUS IMPERADOR** (23), a versão solar, é a surpresa que abre a história difícil: a armadura cai e aparece a
  forma verdadeira dele. Até lá, o hangar mostra-o como «???».

Vestem-se os dois com a marca de exportação `magnus_novo` (hoje, a do S23). Nas outras versões ficam os de sempre.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `estudio.jpg` | O corrompido no Blender: a três quartos, de frente e de costas. |
| `solar.jpg` | O solar nas mesmas vistas. |
| `hangar.jpg` | No hangar do jogo: a mão a fazer-se bazuca e, no fim, o IMPERADOR. |

## O que um perdeu e o outro tem inteiro

| | MAGNUS | MAGNUS IMPERADOR |
|---|---|---|
| Peito | O sol da equipa tapado por um eclipse, preso por quatro garras | O sol destapado e aceso |
| Auréola | Partida, só metade | Inteira, com um fio de luz |
| Cabeça | A gaveta da memória aberta e vazia; uma garra do ECLIPSE no elmo | A gaveta fechada com um sol; uma coroa de raios com gemas |
| Cara (`broken` / `noble`) | Visor rachado: um olho perde o sinal e, de vez em quando, passa um sol que ele não reconhece | O mesmo visor, inteiro e sereno |
| Costas | Três cadeados de lua e correntes | A capa da equipa, em duas bandeiras |
| Cintura | Um farrapo da bandeira | A bandeira inteira |
| Pulso esquerdo | Uma grilheta com a corrente partida | Uma pulseira de gemas |

**Ancas (só dele):** cada perna pende de uma manilha de guindaste, um arco de aço com o pino atravessado.

## A mão que vira bazuca

1. O punho fecha-se e o antebraço engole-o.
2. As quatro chapas dos cantos disparam para a frente, duas a duas, e levam a manga, que passa a ser a boca.
3. Sai o colar de aço, a rodar, e o foguete carrega.
4. Por baixo do cotovelo saltam os dois escapes, e em cima levanta-se a mira.

## A ultimate: a BAZUCA IMPERIAL

O braço já é a bazuca, por isso não cresce outra por cima: os escapes acendem-se enquanto carrega, sai o foguete que se
vê na boca e o fogo sai por trás (`solar_bazooka` em `arena_view.gd`). As regras são as de sempre.

## Como se refaz

```
python3 tools/blender/magnus_novo.py estudio <pasta>    # o corrompido (e perto, braco, escala)
python3 tools/blender/magnus_solar.py estudio <pasta>   # o solar
python3 tools/blender/magnus_novo_jogo.py               # art/robots/magnusnovo.glb, os rigs e as juntas dos dois
```

Os cartões e retratos estão em `art/magnus_novo/` e refazem-se com `ROBOS_NOVOS=magnus_novo ONLY=11,23` em
`tools/render_robot_cards.gd` e `tools/render_portraits.gd`. O teste é `tests/regression/test_robos_novos.gd`.
