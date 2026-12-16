# Modo história: enredo profissional, falas mais lentas, vinhetas de BD e fillers com robôs descartados

## Estado das fases
- **Fase 1: feita.** Commit 1d1c535 no `main`, com a bateria a 112/113 (o `test_power_kit` já falhava antes). Os três APKs estão gerados em `$S/apk/charge-arena-{15c,a15,s23}-1d1c535.apk`.
  - Publicação confirmada na [release apk](https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/releases/tag/apk). Os três ficheiros foram descarregados e verificados por MD5 e SHA-256.

| Perfil | APK da fase 1 | MD5 |
|---|---|---|
| Redmi 15C | [15C](https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/releases/download/apk/charge-arena-15c-1d1c535.apk) | `46c2b437a387fe9779e88223bf750d43` |
| Galaxy A15 | [A15](https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/releases/download/apk/charge-arena-a15-1d1c535.apk) | `e7234c1d9c26f91031c5120519bcf36f` |
| Galaxy S23 | [S23](https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/releases/download/apk/charge-arena-s23-1d1c535.apk) | `79c684d814b85567e35e5428e3a11de9` |

- **Galeria aprovada.** [Folha por bandos](descartados/voltara.jpg) e [catálogo](descartados/catalogo.json) com 48 nomes, paletas, histórias propostas e habilidades. A [folha original](descartados/galeria.jpg) continua disponível. O catálogo contém cinco versões do MAGNUS, o que perfaz 39 robôs nas missões e nove nos fillers.
- **2A · f3e491f.** Seis episódios opcionais com nove relíquias, desbloqueios e habilidades.
- **2B · a3e307e.** As restantes 39 relíquias têm missões em dez bairros. A caderneta reúne as 48.
- **2C · eb6d932.** Voltara com caminhos, nevoeiro e acesso aos episódios. Os nove APKs destas três etapas estão na [release apk](https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/releases/tag/apk), verificados por SHA-256.
- **Fase 3.** Sete páginas por temporada e uma por episódio opcional, num total de 40 vinhetas. Em `art/story/voltara.png`, os robôs reconstruíram Voltara depois do apocalipse. A central da Cidade Alta abastece os bairros de chapa, as oficinas e o mercado de baterias. A serra, as ilhas flutuantes, a praia, a base submarina e o porto espacial fazem parte da mesma paisagem. A planta anterior continua disponível em `tools/voltara.py`. Os marcadores e a progressão continuam no Godot.
- Os APKs de teste de Voltara têm identificadores separados da fase 1 e começam com a progressão normal.

## Contexto
O modo história continua com o mesmo enredo, mas mais bem contado:
- **Até onde vai:** os mesmos acontecimentos (a multa, as propinas, a BATIDA, a Taça, o ECLIPSE, o HÉLIO e o RAIO DE ELITE; na Temporada 2, a corrupção e o sol negro), contados com outro cuidado.
- **Ritmo:** as falas estão demasiado rápidas.
- **Fillers:** episódios à parte com modelos antigos descartados, com nome e história novos.

As tuas escolhas:
- **Formato:** as conversas (romance visual) com vinhetas de manga a cores nos momentos fortes.
- **Fillers:** episódios opcionais no mapa da história, marcados FILLER. Ao vencer um, o robô antigo fica no hangar com o nome novo.
- **Robôs:** o GANCHO escafandro, mais os outros modelos antigos que encontrar ("tem mais antigos, veja bem").
- **Ritmo:** mais lento, e só avança quando tocas.

### O que já existe
- **`scripts/story/story_script.gd`:** o guião, com cerca de 250 falas. As entradas são SCENE, VERSUS, NARRADOR, AGENTE e LOCUTOR; as opções são mood, fx, phone e face:dark. Tem `INTRO`, `OPENING`, `LINES` e `S2_*`.
- **`scripts/story/story_talk.gd`:**
  - `TYPE_SPEED = 40`;
  - o cartão de capítulo fica `TITLE_SECONDS = 2.2`;
  - um toque acaba a fala e o seguinte salta logo.
- **`scripts/main.gd`:**
  - a história corre em `start_story`, `begin_story`, `finish_story`, `story_entries` e `story_recap`;
  - o progresso fica em `skins.story_won` (`n%d`, `h%d`, `p%d`, `treino`);
  - o mapa abre com `hud.open_bosses()`.
- **Modelos antigos:** o `kit.glb` tem 615 peças, com várias gerações por robô:
  - BATIDA: 2, 3, 4, 5, 7, 10 e 11;
  - ECLIPSE: 2 a 8;
  - ÓRBITA: 2, 3, 4, 5, 6, 9 e 10;
  - MAGNUS: 2, 3, 4, 5 e 10;
  - FAÍSCA: 2, 3, 4, 9 e 10;
  - HÉLIO: 2, 3 e 6;
  - BIT, BROTO, BIGORNA, ROSCA e SALVO: 2 e 3.

  O GANCHO escafandro e o GANCHO v2 continuam como funções em `tools/blender/mech_cast.py` (`gancho_hull`, `gancho_head`, `gancho_torso`…). O `gancho_pirate.py` reaproveita os mesmos nomes por cima, por isso esses dois têm de ser registados com nomes novos.
- **Blender:**
  - `tools/blender/story_portraits.py` já monta qualquer robô do roster no Blender (Cycles);
  - `tools/blender/story_scenes.py` faz os cenários `rua`, `quarto`, `estadio` e `cidade`.

## Fase 1: ritmo das falas e a história oficial reescrita
**Ritmo (`story_talk.gd`):**
- as letras passam de 40 para 24 por segundo;
- há pausas de 0,15 s nas vírgulas e de 0,35 s em `. ! ? …`;
- depois de a fala aparecer, os toques são ignorados durante 0,4 s, para não saltar falas sem querer;
- o cartão de capítulo passa a 3,4 s, o cartão VS a 3,4 s e o fundido a 0,5 s.

**Guião (`story_script.gd`):** a mesma estrutura de dados e os mesmos combates, pela mesma ordem; o código do `main.gd` quase não muda.

**Temporada 1 (NORMAL):**
- **Prólogo novo, curto:** o ECLIPSE nos bastidores do estádio, a comprar um dirigente. O vilão aparece logo, mas sem se revelar.
- **Capítulos 1 a 4:** a multa, a chamada, o treino e a cerimónia, reescritos e com mais textura. O BIT tem mais dúvidas e motivos, e a BATIDA tem os seus. O HÉLIO é apresentado como campeão.
- **As 11 rondas:** cada rival tem personalidade própria. As pistas da sabotagem aparecem aos poucos.
- **Três interlúdios ("Entretanto…"):**
  - na oficina, à noite, o BIT quase desiste;
  - o ECLIPSE e o MAGNUS a planear;
  - o BIT descobre a prova da sabotagem.
- **O HÉLIO ensina o RAIO DE ELITE** e segue-se a final com o ECLIPSE.
- **Epílogo:** fecha com um gancho para a Temporada 2, com o HÉLIO sozinho e a luz negra no peito.

**Temporada 2 (DIFÍCIL):** os mesmos passos de hoje:
- o MAGNUS na cidade e o MAGNUS IMPERADOR;
- as silhuetas corrompidas;
- a BATIDA;
- o ECLIPSE na meia-final;
- a final com o HÉLIO.

Acrescento dois interlúdios: as memórias do MAGNUS IMPERADOR e as pistas que apontam para o HÉLIO. O desfecho fica mais forte.

**Regras de escrita:**
- falas curtas e naturais, até cerca de 140 caracteres, para caberem na caixa;
- menos pontos de exclamação;
- cada cena tem um objetivo e uma viragem.

**Traduções:** todas as falas novas nas cinco línguas, no `localization/translations.csv`, editado em bytes com CRLF. As linhas antigas ficam.

**Entrega:** APK da fase 1.

## Fase 2: os descartados, em três partes (cada uma com APK)
- **2A: fillers e relíquias no jogo.**
  - O pipeline das relíquias: kit `relic_*`, roster, `Skins.CATALOG` com `relic_of`, a abilidade aprimorada ×2, cartões, retratos e caras.
  - O Bando do ECLIPSE (6) e a Tripulação do GANCHO (3) como arcos filler opcionais, com as relíquias a entrar no hangar.
- **2B: coleção.**
  - Os outros 39 em bandos, com as missões da cidade (cada uma com a sua regra).
  - A caderneta com silhuetas e pistas, a revelação peça a peça, os prémios por bando e a PLATINA a 100%.
- **2C: o mapa gigante, Voltara, a Cidade do Parafuso.**
  - Substitui a grelha da história: a estrada oficial, os ramos com placas e o nevoeiro que clareia.
  - As arenas nas suas regiões e os bairros das missões.

Os pormenores de cada parte estão nas secções abaixo.

1. **Galeria dos descartados (feita: 48 versões; falta a folha com as cores novas):**
   - monto cada versão antiga que ainda se consiga fazer (as peças do kit por geração, mais o GANCHO v2 e o escafandro);
   - envio-te uma folha com todas, com nomes e histórias propostos;
   - tu escolhes quais entram. Proponho 5 ou 6, com o escafandro incluído.
2. **Os robôs no jogo:**
   - **Kit:** um `tools/blender/relic_cast.py` novo regista as peças antigas que foram sobrepostas com nomes `relic_*`, chamando as funções que ainda estão em `mech_cast.py`. Por exemplo, `part("relic_gancho_hull")(lambda q: mech_cast.gancho_hull(q, name=…))`.
   - **Roster:** entradas novas no `roster.json` (índices 24 em diante) e no `Skins.CATALOG`, com o campo novo `"relic_of": <robô base>`.
     - O `Skins.base_of()` passa a ler o `relic_of`, para a voz, a música e o Castle Siege. O `hard_of` não se usa, para não estragar o `hard_of_boss()`.
     - **Sem ultimate (pedido teu):** no lugar da ultimate, cada relíquia traz uma abilidade aprimorada, uma das abilidades normais com o dobro da força (por exemplo, o LASER ×2), com a cor própria do descartado. No hangar aparece como "ABILIDADE APRIMORADA: LASER ×2".
   - **Imagens:** cartões, retratos e caras da história com `ONLY=24,…`, com o procedimento do brilho.
   - **Ranqueado:** as relíquias ficam fora dos rivais (o `rival()` já só sorteia de 1 a 23).
   - **Como se desenrola (bandos):** os 48 descartados agrupam-se em bandos, um por piloto original. Os nomes ligam-se ao original e as cores são próprias.
     - Cada bando é um arco filler de 3 episódios opcionais no mapa da história. O último episódio é o chefe do bando, e cada membro vencido fica no hangar.
     - **O Bando do ECLIPSE:** as 6 versões antigas do ECLIPSE (n.º 07, 37, 38, 39, 40 e 41), em tons escuros, com nomes de eclipse: UMBRA, PENUMBRA, NOVILÚNIO, CORONA NEGRA, NADIR e OCASO.
       - São os sabotadores que puseram os chips.
       - O arco abre depois do interlúdio "ENTRETANTO": o BIT segue-os pelas oficinas.
     - **A Tripulação do GANCHO:** o escafandro (n.º 26) e os GANCHO v1 e v2 (n.º 03 e 25), em cores do mar. O ESCAFANDRO é o mergulhador.
       - O arco abre depois de venceres o GANCHO.
     - **Os outros (pedido teu): colecionáveis, fora da história oficial.** São BATIDA ×7, ÓRBITA ×7, FAÍSCA ×5, MAGNUS ×4, SALVO ×3, ROSCA ×3, HÉLIO ×3, BROTO ×2, BIGORNA ×2 e BIT ×2, em bandos com nomes ligados ao original (por exemplo, os da FAÍSCA: RELÂMPAGO, CENTELHA e CHISPA).
       - Ganham-se em "missões da cidade", pequenos episódios curtos. Por exemplo: o BIT vai ao mercado, apanha um bando de descartados a assaltá-lo e ajuda o AGENTE a travá-los. Cada missão é um combate, e cada membro vencido entra na coleção.
       - **Cada um com história própria (pedido teu):** em bando ou sozinho, cada descartado tem lore escrita a partir do seu aspeto (forma, armas, cores). A lore vai no texto "about" do hangar e nas falas da missão.
       - **Tem de ser divertido desbloquear e explorar (pedido teu):**
         - **O mapa gigante, Voltara, a Cidade do Parafuso (pedido teu):** substitui a grelha atual do mapa da história.
           - A estrada principal tem os capítulos e as rondas da história oficial.
           - Dela saem ramos para os fillers e as missões da cidade, com placas e frases que convidam a explorar ("Ouvem-se marteladas na Forja a esta hora… vais espreitar?").
           - O mapa começa às escuras (nevoeiro). À medida que avanças, os sítios descobertos acendem-se e os caminhos à volta ficam à vista.
           - **As arenas no mapa (pedido teu):** cada arena fica na região certa da cidade e à volta:
             - a Floresta no bosque;
             - a Base Submarina ao largo da praia;
             - a Ilha Jardim no mar;
             - a Estação Orbital no porto espacial, no alto da serra;
             - o Posto Terrestre na planície;
             - a Cidade Alta no centro;
             - a Arena Aurora e o Circuito no bairro do circuito;
             - o Ferro-Velho do MATA-MATA na zona industrial;
             - os mapas do Castle Siege (Ilhas, Floresta…) nas regiões deles.

             Cada nó leva o nome e a imagem da arena.
           - **Imagem e desenho:** a imagem da cidade vem de cima, renderizada no Blender com as peças dos nossos mapas. Os caminhos, os nós, as placas e o nevoeiro desenham-se no Godot por cima, para se poderem traduzir e mudar com o progresso.
           - **Toque:** arrasta-se e aproxima-se com dois dedos; tocar num nó abre a cena ou o combate.
           - **15C:** uma só textura de tamanho contido e o nevoeiro num shader simples.
         - **Bairros:** Mercado, Porto, Ferro-Velho, Observatório, Forja, Estufa… com marcadores de missões que vão aparecendo à medida que avanças na história.
         - **Cada missão tem uma regra própria:** impedir a fuga com o saque antes do tempo acabar, 2 contra 1, um chefe blindado, muralha extra, tijolos-isco… Abre com uma cena curta do bando.
         - **Caderneta da coleção:** silhuetas com pistas ("visto no Porto, à noite") e contagem por bando.
         - **Revelação ao desbloquear:** o descartado é reconstruído peça a peça, como os emblemas do ranqueado, e aparecem o nome, a lore e as cores.
         - **Prémios:** um bando completo dá uma pintura ou um título, e 100% dá a PLATINA.
       - **PLATINA:** desbloquear todas as skins (as oficiais e as relíquias) dá a PLATINA no fim do jogo: um ecrã de troféu, a pintura Platina e o título no perfil.
   - **Cores e lore (pedido teu):** cada relíquia tem uma paleta nova, diferente da do robô atual.
     - Só o GANCHO escafandro entra no bando dos piratas do GANCHO, como mergulhador do navio, em azul-marinho, latão e verde-mar.
     - Os outros têm lore própria, sem ligação aos pilotos: ladrões, contrabandistas, sucateiros, caçadores de prémios… cada um com o seu bando e o seu passado.
     - A folha da galeria mostra cada um com o nome, as cores e a lore propostos.
3. **Os episódios:**
   - **Enredo:** cada filler é um episódio com uma dessas relíquias e o seu bando (o escafandro com os piratas, os outros com os bandos deles). É fora da Taça e não muda o enredo oficial.
   - **Guião:** cada filler tem 2 ou 3 cenas, um combate e o desfecho (`story_script.gd`: `FILLERS = {id: {"after": passo oficial, "skin": …, "intro": […], "won": […], "lost": […]}}`).
   - **Cenário e arena:**
     - o cenário novo `ferro_velho` em `story_scenes.py`;
     - um tema de arena "Ferro-Velho" em `arena_theme.gd`, derivado de `terra` com tons de ferrugem.
   - **`main.gd`:** `story_entries()` junta as entradas filler (`"filler": true`), que abrem depois do passo oficial em que estão.
     - `start_filler`, `begin_filler` e `finish_filler` seguem o `begin_story`.
     - Gravam `story_won` com `f<id>` e desbloqueiam a skin.
   - **Mapa da história (`game_hud.gd`):** os cartões filler aparecem com a etiqueta FILLER e uma moldura própria.

**Entrega:** APK da fase 2.

## Fase 3: vinhetas de BD
- As 20 páginas têm duas vinhetas cada. São sete páginas por temporada e uma por episódio opcional.
- As ilustrações de manga a cores em `art/story/panels/<página>_<n>.jpg` foram geradas de raiz com os modelos dos robôs como referência. Os balões mostram emoções através de símbolos. O Godot apresenta as legendas traduzidas numa faixa própria e mantém as proporções de cada imagem.
- O antigo gerador `tools/blender/story_panels.py` guarda estudos em `.godot/story_pose_studies/` para preservar as ilustrações do jogo.
- **No jogo:**
  - **Formato:** a entrada nova `PAGE` em `story_script.gd`: `[PAGE, "", {"panels": [...], "captions": [...]}]`.
  - **Ecrã (`story_talk.gd`):** a página aparece com moldura e calhas. Cada toque traz a vinheta seguinte, com um deslize, e as legendas vêm traduzidas.
  - **Memória:** as texturas carregam ao abrir a página e libertam-se ao sair. No 15C, o `tools/export_apk.sh` reduz `art/story/panels` como já faz com as caras.

**Entrega:** APK da fase 3.

## Ficheiros principais
- **Código:**
  - `scripts/story/story_script.gd` (guião, FILLERS, PAGE);
  - `scripts/story/story_talk.gd` (ritmo, páginas);
  - `scripts/main.gd` (fillers);
  - `scripts/ui/game_hud.gd` (mapa com FILLER);
  - `scripts/progression/skins.gd` (relíquias, `base_of`);
  - `scripts/presentation/arena_theme.gd`.
- **Blender:**
  - `tools/blender/relic_cast.py`, `story_panels.py` e `story_scenes.py`;
  - `mech_kit.py` e `robot_kit.py` (para registar as relíquias).
- **Dados e imagens:**
  - `art/robots/roster.json`, `localization/translations.csv`;
  - `art/story/panels/`;
  - os cartões, retratos e caras novos.
- **Exportação:** `tools/export_apk.sh` (o tamanho das vinhetas no 15C).

## Verificação
- **Testes:**
  - `tests/regression/test_story_bosses.gd` atualizado: as entradas filler e a ordem oficial igual;
  - `tests/regression/test_story_script.gd`, novo, verifica que:
    - todas as falas têm um falante válido;
    - nenhuma passa do limite de caracteres;
    - todas têm tradução nas 5 colunas do CSV;
    - cada PAGE aponta para imagens que existem;
    - o ritmo segue as constantes.
  - `tests/regression/test_relics.gd`, novo, verifica que:
    - as peças `relic_*` existem no kit;
    - o `base_of` devolve o robô base;
    - o `hard_of_boss` não muda;
    - vencer o filler desbloqueia a skin.
- **Bateria completa:** o `test_power_kit` já falhava antes.
- **Capturas no S23, A15 e 15C:** uma conversa a escrever devagar, um cartão de capítulo, uma página de vinhetas, o mapa com os fillers, um combate filler e as relíquias no hangar.
- **15C:** um teste de resistência curto (`$S/sim/soak.gd`) que abre páginas de vinhetas e conversas, para confirmar que a memória não cresce.
- **Cada fase acaba assim:** commit no `main` só com os ficheiros listados (nunca `docs/mockups/dobraveis/prompt-e-fontes.md`), três APKs nas vagas seguintes, verificação do md5 e envio das ligações.

## Voltara LAB

O APK de leitura usa o pacote separado `org.chargearena.voltarahistorialab`. No mapa, escolhe a temporada e toca num ponto ou em **Capítulos**. Cada sessão de leitura mostra apenas um capítulo, interlúdio, epílogo ou episódio secundário. Os diálogos seguem o resumo do jogo e incluem o desfecho dos encontros. Ao terminar ou tocar em **Voltar ao mapa**, escolhes o destino seguinte. Os vistos da lista duram até fechares a aplicação e não contam como vitórias.

```sh
tools/export_apk.sh voltara-lab.apk org.chargearena.voltarahistorialab "Voltara LAB" "$(git rev-parse --short HEAD)" open_test,story_lab,redmi15c
```
