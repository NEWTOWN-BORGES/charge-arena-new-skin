# Os sons da LUTA: de onde vêm

Todas as gravações são **CC0** (domínio público: podem usar-se num jogo à venda e não obrigam a créditos) e vêm da
[OpenGameArt](https://opengameart.org). Aqui ficam os nomes de quem as fez, porque o merecem. A página de cada pacote é
`https://opengameart.org/content/<página>`.

Os sons do jogo não são as gravações: `tools/compose_fight_real.py` junta-as em camadas (o golpe seco, o corpo, a chapa dos robôs, o
grave que se sente, a sala), acerta o volume de cada um e escreve `audio/sfx/fight/` e a lista `art/fight/sons.json`. A mistura ao
vivo (eco de cada campo, câmara lenta, música que se baixa para os golpes grandes, locutor) está em `scripts/fight/fight_sound.gd`.

| Para quê | Página | Quem fez |
|---|---|---|
| Socos e pontapés | `37-hitspunches`, `35-wooden-crackshitsdestructions` | Independent.nu |
| | `3-melee-sounds` | remaxim |
| | `12-wet-towel-hittingfallingpunching-floor-sounds`, `metal-interactions`, `swish-bamboo-stick-weapon-swhoshes`, `20-rustles-dry-leaves` | qubodup |
| Lâminas e escudos | `20-sword-sound-effects-attacks-and-clashes`, `10-impactshield-blocks`, `crowd-shoutingspeaking-ambience` | StarNinjas |
| | `medieval-sound-effects-weapon-impacts` | Ben Jaszczak e Brian Nelson |
| | `fantasy-weapons-and-apparel-sfx-library` | Vehicle |
| | `swishes-sound-pack` | artisticdude |
| Metal | `metal-impact-sounds` | BMacZero (Brian MacIntosh) |
| | `wood-and-metal-sound-effects-volume-2` | Ogrebane |
| De tudo um pouco | `100-cc0-sfx`, `100-cc0-sfx-2`, `75-cc0-breaking-falling-hit-sfx`, `25-cc0-bang-firework-sfx`, `50-cc0-sci-fi-sfx`, `80-cc0-rpg-sfx` | rubberduck |
| | `50-rpg-sound-effects` | Kenney |
| Explosões e canhões | `chunky-explosion` | Joth |
| | `muffled-distant-explosion` | NenadSimic |
| | `battle-at-sea` | Thimras |
| Trovões e eletricidade | `rain-long-thunder` | WuxiaScrub |
| | `electricity-game-sound-pack` | faxcorp |
| | `electric-buzz` | themightyglider |
| | `light-sabre-sounds` | aquinn |
| | `overloading-sound` | jwiese |
| Madeira, fogo, mar e vento | `tree-creaking`, `fire-crackling` | AntumDeluge |
| | `fireplace-sound-loop` | PagDev |
| | `water-waves` | transitking |
| | `40-cc0-water-splash-slime-sfx` | rubberduck |
| | `bubbles-pop` | farfadet46 |
| | `beach-ocean-waves` | jasinski |
| | `wind-whoosh-loop` | SketchMan3 |
| | `solo-seagull-sound-effects` | Rango Mango |
| Passos | `fantozzis-footsteps-grasssand-stone` | Fantozzi |
| | `footsteps-leather-cloth-armor` | HaelDB |
| Tambores | `horde-war-drums-loop` | William Hector |
| | `52-cc0-drums-and-synths` | fvcalderan |
| Público e locutor | `applause-in-a-large-hall-or-church` | eXpl0it3r |
| | `female-warrior-cheer` | SkyRae |
| | `voiceover-pack-fighter-40-taunts` | Kenney |
| Música do estádio | `determination-anime-style-music` («Determination») | HydroGene |
| Música do navio | `determined-pursuit-epic-orchestra-loop` («Determined Pursuit») | Emma_MA |
| Música da última ronda | `boss-battle-music` («Epic Boss Battle») | Juhani Junkala (SubspaceAudio) |
| Música do BROTO EM FLOR | `bosskoto` («Boss_Koto») | G_P |
| Música do FAÍSCA CELESTE | `boss-battle-2-symphonic-metal` | nene |
| Música do REI DOS MARES | `pirates-orchestra-208` («Pirate's Orchestra») | Dizzy Crow |

Para os voltar a fazer: descarregar cada pacote para uma pasta com o nome da página e correr
`python3 tools/compose_fight_real.py <pasta>` (precisa de `numpy` e do `ffmpeg`).
