# A BD com os robôs de agora

Os quadros são montados em Blender com os modelos do jogo (`tools/blender/*_novo.py`): pose, câmara e luz. `cena_bd.py` tira da cena as
passagens (contornos, matérias, luz) e `tinta.py` desenha por cima: traço, sombras em duas cores, tracejado, raios, estouros e cúpulas.
`pagina.py` monta a folha: molduras, balões, legendas e sons.

A pasta de trabalho fica fora do Git: `.qa/bd`, ou a que estiver em `BD_CASA`. Ordem, para o capítulo 1:

1. `python3 robos_bd.py bit agente mota batida`: os robôs prontos a posar.
2. `python3 fundos.py`: os cenários pintados de `docs/bd/cenarios`, ampliados com `amplia.py`.
3. `python3 cena_bd.py c01 P01Q02 …` e `python3 tinta.py c01 P01Q02 …`: os quadros. (`--rapido` na primeira, para uma prova.)
4. `python3 c01_paginas.py`: as folhas.

O capítulo 3 e a derrota são iguais, com `c03`, `c03_tinta.py` e `c03_paginas.py`. Os disparos são rajadas de dardos de luz
(`rajada`), como no jogo.

Precisa de `bpy`, `numpy`, `scipy`, `Pillow` e `OpenEXR`. Letras em `$BD_CASA/letras`: Comic Neue (Bold e BoldItalic) e Bangers, do
Google Fonts, as duas com licença OFL.

## O leitor no jogo

`leitor/leitor.patch` é o leitor da BD (a prévia em CAPÍTULOS e as folhas na História) tal como vai no APK, por cima do `main`
no commit `90d7d23`: `git apply tools/bd/leitor/leitor.patch`, `capitulos.png` para `art/ui/icones/` e as folhas de `docs/bd/paginas`.
