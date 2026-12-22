# BIGORNA novo: a máquina de carregar e escavar pesos

O BIGORNA refeito pelas regras de construção do BIT novo, com o tamanho e o feitio dele: forte, largo e
robusto. Tem 1,82 m até ao teto da cabine (1,91 m com o pirilampo) e 1,2 m de largura; o BIT novo é mais
alto e esguio, o ROSCA novo tem a mesma altura mas metade do corpo.

Veste o BIGORNA no jogo só nas versões exportadas com a marca `bigorna_novo` (hoje, a do S23). Nas outras
fica o BIGORNA de sempre, e o BIGORNA DE FORJA não muda.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `hangar.jpg` | O BIGORNA novo no hangar do jogo: mão, broca, lado e costas. |
| `braco.jpg` | A mão a transformar-se na broca, passo a passo. |
| `escala.jpg` | O BROTO, o ROSCA, o BIGORNA e o BIT novos à mesma escala. |
| `couraca.jpg` | A ultimate: na arena, de perto e no Castle Siege. |

## Como está feito

- **Cabeça:** a cabine de uma escavadora. O visor é o para-brisas (um trapézio, com o limpa-vidros
  pousado em baixo), entre faixas de perigo; tem retrovisores, faróis de trabalho, puxador na porta e o
  pirilampo na gaiola. A cara são dois olhos quadrados e pesados (estilo `cabin` em
  `robot_face.gdshader`), com todas as emoções.
- **Tronco:** em V. Visto de lado, o peito sai para a frente, a cintura recua e os depósitos fazem o
  contrapeso. Dois capôs com puxador e grelhas, a fornalha de quatro barras, a chapa «03» e três
  contrapesos de aço no lugar dos abdominais.
- **Ancas (só dele):** a coroa giratória de uma escavadora, dentada e aparafusada, onde o tronco assenta;
  de cada lado, um redutor de lagarta com oito parafusos; à frente, o para-choques.
- **Braços:** lanças hidráulicas, com o cilindro no lugar do bíceps. Os ombros são cúpulas baixas com
  farol e rebordo de perigo.
- **Pernas:** o cilindro da coxa faz de quadríceps, a canela é uma lâmina de bulldozer com gume de aço e
  o pé assenta numa lagarta que dobra com os dedos.
- **Costas:** dois depósitos com cintas, contrapeso «40», escape com tampa e gancho de reboque.
- **Na mão esquerda** carrega uma bigorna de 40 quilos pela pega.

## A mão que vira broca

1. A mão fecha-se em punho.
2. Os cinco gomos amarelos que forram o antebraço levantam-se um a um e abrem como uma garra de sucata.
3. O punho recolhe para dentro do antebraço e sai o trado.
4. Os gomos fecham-se à volta do trado, agora com o lado de aço e a hélice para fora, a rodar.
5. A coleira do cotovelo roda e tranca. A cada tiro, a broca roda.

## A ultimate: a COURAÇA

Uma armação de aço com faixas de perigo e vidros de cristal desce por um cabo sobre cada tijolo, do meio
da muralha para as pontas; no fim, os cabos içam-nas outra vez. No Castle Siege, as armações vestem as
ameias do castelo enquanto a couraça dura, e a de um tijolo que se parte desaparece com ele. As regras são
as de sempre. Na arena 3 contra 3, que tem seiscentos tijolos, fica a couraça leve.

## Como se refaz

```
python3 tools/blender/bigorna_novo.py estudio <pasta>     # frente, três quartos, lado e costas
python3 tools/blender/bigorna_novo.py braco <pasta>       # a transformação
python3 tools/blender/bigorna_novo.py escala <pasta>      # ao lado dos outros robôs novos
python3 tools/blender/bigorna_novo.py couraca <pasta>     # a armação da ultimate
python3 tools/blender/bigorna_novo_jogo.py                # art/robots/bigornanovo.glb, o rig e as juntas
```

Os cartões e retratos desta versão estão em `art/bigorna_novo/` e refazem-se com
`ROBOS_NOVOS=bigorna_novo ONLY=4` em `tools/render_robot_cards.gd` e `tools/render_portraits.gd`.
O teste é `tests/regression/test_robos_novos.gd`.
