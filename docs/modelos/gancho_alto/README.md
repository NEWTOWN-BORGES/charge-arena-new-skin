# GANCHO alto: o corsário no corpo do BIT novo

Uma proposta que ficou de lado: o GANCHO novo é outro (`docs/modelos/gancho_novo`).

O GANCHO de sempre, com todas as peças, posto no corpo do BIT novo: as ancas à mesma altura
(1,12 m), as pernas compridas e esguias e os braços compridos. Não tem cabeça, como o GANCHO de
sempre: o olho continua na vigia da cúpula, por cima da pipa.

Por agora só existe no Blender: o GANCHO do jogo não muda.

## Ficheiros

| Ficheiro | O que é |
|---|---|
| `trio.jpg` | O GANCHO de sempre, o GANCHO alto e o BIT novo lado a lado. |
| `estudio-*.jpg` | Renders de estúdio (Cycles): frente, lado e costas. |
| `ancora.jpg` | O braço direito em canhão e com a âncora formada (a ultimate). |
| `perto.jpg` | Grandes planos: o olho, a pipa, a capa, o ombro, a cintura, a coxa, o joelho e a bota. |
| `gancho_alto.blend` | O modelo para abrir no Blender. |

## Como se refaz

Tudo sai do script `tools/blender/gancho_alto.py` (Python com o módulo `bpy`):

```
python3 tools/blender/gancho_alto.py estudio <pasta>    # frente, lado e costas
python3 tools/blender/gancho_alto.py ancora <pasta>     # o braço em canhão e em âncora
python3 tools/blender/gancho_alto.py perto <pasta>      # os grandes planos
python3 tools/blender/gancho_alto.py trio <pasta>       # GANCHO de sempre, GANCHO novo e BIT novo
python3 tools/blender/gancho_alto.py blend <ficheiro>   # o .blend
```

## Como está feito

- **As mesmas peças:** o script chama as funções do GANCHO v3 (`tools/blender/gancho_pirate.py`)
  através de uma semelhança (escala uniforme e deslocação), que põe cada conjunto no tamanho e no
  sítio do corpo novo. Nada é redesenhado à mão, por isso os pormenores são todos os de sempre.
- **Tronco:**
  - a pipa: as aduelas, os arcos com cravos, a vigia do núcleo, a espicha, o batoque, o talabarte
    com a fivela, o «07» e a etiqueta;
  - a cúpula, com a vigia do olho, o bico, os cubos e a luneta;
  - a capa de placas na verga, com os braços da verga;
  - o cabrestante da cintura e o baú do tesouro da bacia.
- **Ombros e braços:**
  - os suportes com o munhão, a capa com chaveta, o pescoço de cisne e o pino;
  - as dragonas com a franja de latão;
  - os braços de casaca, com a corda-tendão e o cotovelo de eixo de carreta;
  - a manga com o canhão de lona e os botões, e a mão de luva;
  - o antebraço-canhão, com todas as peças que se fazem âncora (rig `gancho2`, pista `anchor`).
- **Pernas:**
  - vão inteiros, só mudados de tamanho: a forquilha da anca, o garfo e o eixo do joelho, o canhão
    da bota, o molinete, a dobradiça de leme do tornozelo e o pé com a biqueira de latão;
  - esticam-se até às juntas novas: a coxa (calções, liga com o laço, talha) e o cano da bota
    (correias com fivela, cordas-tendões). O cano tem três correias, porque é o dobro do do v3.
