# O movimento dos robôs

Os 24 robôs novos mexem-se como num jogo de tiros. Vale para o jogo original, o Castle Siege, o hangar e o lobby. Os robôs
antigos (A15 e 15C) continuam com o andar de sempre.

## As peças

| Ficheiro | O que faz |
|---|---|
| `scripts/presentation/robots.gd` (`_build_limbs`) | Monta o corpo em juntas: bacia, ombreiras, braços, antebraço e mão esquerdos |
| `scripts/presentation/robot_motion.gd` | O animador: põe o corpo todo na pose certa, a cada imagem |
| `scripts/presentation/robot_clips.gd` | Os gestos, as danças, as manias e o jeito de cada robô |
| `scripts/castle_siege/robot_gait.gd` | Liga o Castle Siege ao animador |
| `scripts/presentation/arena_view.gd` (`drive_pilot`) | Liga o jogo original |
| `scripts/ui/game_hud.gd` (`build_moves`) | A faixa de movimentos do hangar |

## O que fazem

- **Parados:** respiram, passam o peso de uma perna para a outra, olham em volta e, de vez em quando, fazem uma mania só deles.
- **A andar, a correr e de lado:** a bacia vira-se para onde vão e o tronco continua a apontar em frente. O pé de apoio fica
  preso ao chão; o joelho e a anca saem daí.
- **A disparar:** esticam o braço da arma em frente, à altura do ombro, e recuam a cada tiro. O BIT, a ÓRBITA, o FAÍSCA e as
  versões deles amparam-na com a outra mão. Dois segundos sem disparar e baixam-no.
- **Agachar, saltar, aterrar, deslizar, rebolar e escalar.** A rebolar, o corpo assenta sempre no chão pela peça mais baixa.
- **Rodar no lugar:** os pés ficam plantados e só depois dão um passinho, um de cada vez.
- **Levar dano, ficar atordoado, festejar, perder.** O vencedor dança.

## O jeito de cada um

Está em `STYLES`: o ritmo, a ginga, os pés afastados, os braços, a postura, o saltitar e as manias. O FAÍSCA corre como um
ninja, a ÓRBITA quase não pesa, o ROSCA anda curvado, o BIGORNA e o MAGNUS são pesados. Os corrompidos andam curvados e têm
espasmos.

## Um gesto novo

Junta-se a `CLIPS`: a duração e, para cada campo da pose, as chaves `[segundo, valor]`. Se puder ser pedido, o nome vai também
para `EMOTES` e a etiqueta para `MOVES`, em `game_hud.gd`.

O teste é `tests/regression/test_movimento.gd`.
