# Os corrompidos

O ECLIPSE cravou-lhes um chip na cabeça (o disco negro com o aro de néon) e apagou-lhes a memória. São os robôs novos de
sempre, no mesmo corpo, com outras peças: cores escuras, rachas de néon e adereços só deles. Aparecem na história difícil.

![folha](folha.jpg)

| Robô | Néon | O que o distingue | Modelo |
|---|---|---|---|
| SALVO BLINDADO | vermelho | quatro óculos de visão noturna, blocos de blindagem, grades, casulo em cada ombro com dentes, bandeira da caveira | `salvo_blindado.py` |
| ÓRBITA DOURADA | ouro | o buraco negro atrás da cabeça, a bolha rachada com o robozinho possuído, o anel partido | `orbita_dourada.py` |
| BROTO SELVAGEM | lima | três plantas carnívoras no jarro rachado, trepadeiras com espinhos, dentes à volta do visor | `broto_selvagem.py` |
| BIGORNA DE FORJA | lava | a fornalha com dentes no peito, três chaminés com labaredas, cornos, correntes, a bigorna ao rubro | `bigorna_forja.py` |
| ROSCA TURBO | azul | o turbo com quatro escapes, dois braços a mais com serras, um óculo estalado | `rosca_turbo.py` |
| FAÍSCA TEMPESTADE | roxo | a máscara de oni com chifres, tambores com espigões num aro de raios, dois sabres | `faisca_tempestade.py` |
| BATIDA NEON | rosa | a máscara com o sorriso cosido, o leque de seringas, a bata rasgada | `batida_neon.py` |
| GANCHO NEGRO | verde | o bicórnio da caveira, o papagaio de ossos, os tentáculos do Kraken, a capa-bandeira | `gancho_negro_novo.py` |

O que é comum está em `tools/blender/corrupcao.py`: o chip, as rachas (assentes na superfície por raios), os cristais, as
correntes, os tentáculos e o que troca as peças de um robô (`patch()` de cada um). Cada modelo tem os comandos de sempre:

    python3 tools/blender/<modelo>.py estudio <pasta> [vistas]

## No jogo

`python3 tools/blender/versoes_jogo.py <modelo>` faz o kit de um (`tudo`: os de todos), com o mesmo cozinheiro do robô de
origem. Cada corrompido veste-se com a marca de exportação do seu robô (`Robots.WORN_WITH`), tem a mesma arma e o mesmo braço
que se transforma, e:

- **a cara é má:** os olhos fecham-se em cunha e o ecrã falha às tiras (`evil` em `shaders/robot_face.gdshader`);
- **o corpo treme:** anda curvado e a cabeça dá esticões (`glitch` em `scripts/presentation/robot_clips.gd`);
- **os acessórios mexem-se:** o que roda (`spin`), o que flutua (`float`) e o que baloiça (`swing`,
  `scripts/presentation/swinger.gd`): os tentáculos, o papagaio, as plantas carnívoras, as labaredas, as serras.

Os cartões e retratos estão em `art/<robô>_novo/`. O teste é `tests/regression/test_robos_novos.gd`.
