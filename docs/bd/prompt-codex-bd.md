# Prompt para o Codex: a BD manga do modo História, de raiz

Copia o texto abaixo para o Codex. Esta versão substitui a anterior: as fichas dos robôs já estão feitas e a cidade de Voltara já tem mapa 3D e bíblia.

**Projeto:** Charge Arena, um jogo Godot 4.7 no GitHub: `NEWTOWN-BORGES/charge-arena-new-skin`. Continua no ramo `codex/bd-manga`, onde estão as fichas (não abras um ramo novo).
- **As fichas dos robôs:** https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/tree/codex/bd-manga/docs/bd/fichas
- **O índice das fichas:** https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/blob/codex/bd-manga/docs/bd/fichas/README.md#elenco-completo
- **A cidade (bíblia, planta e vistas do mapa 3D), no `main`:** https://github.com/NEWTOWN-BORGES/charge-arena-new-skin/tree/main/docs/voltara (o texto está em `docs/voltara/cidade.md`). Traz a pasta para o teu ramo com `git fetch origin main` e `git checkout origin/main -- docs/voltara`.
- **Lê também:** `docs/bd/plano-bd.md`, `scripts/story/story_script.gd` e o registo `docs/bd/faltas.md`.

**Objetivo:** transformar todo o modo História numa banda desenhada digital em estilo manga, 100% ilustrada em 2D e desenhada de raiz. O jogador lê a BD, joga a batalha contra o rival e volta à BD para ver como acabou.
- Os outros modos do jogo não mudam (o jogo original, o Castle Siege, o MATA-MATA, o ranqueado e o estilo BD das opções).
- Não reutilizes as 40 vinhetas atuais (`art/story/panels/`) nem nenhuma imagem antiga da História: redesenha tudo.

**Regras de conteúdo:**
1. **O guião é a fonte:** `scripts/story/story_script.gd`.
   - Mantém a ordem dos capítulos, os acontecimentos, as falas, as personalidades e os desfechos.
   - Adapta cada fala a balões curtos em português de Portugal, sem mudar o sentido. Guarda a fala original ao lado, nos dados.
   - Não inventes enredo para tapar lacunas.
2. **Os capítulos, por esta ordem:**
   - **Temporada 1:** Prólogo «NAS SOMBRAS»; Cap. 1 «A MULTA»; Cap. 2 «UMA CHAMADA»; Cap. 3 «O TREINO», com a luta de treino com a BATIDA; Cap. 4 «A TAÇA».
   - **As 11 rondas da Temporada 1:** ROSCA, SALVO, BIGORNA, BATIDA, BROTO, GANCHO, ÓRBITA, FAÍSCA, MAGNUS, HÉLIO e ECLIPSE. Cada uma com o antes, a luta e o depois, os interlúdios (A OFICINA, ENTRETANTO, A PROVA) e a lição do HÉLIO.
   - **Epílogos da Temporada 1:** «O CAMPEÃO» e «MAIS TARDE».
   - **Temporada 2:** «O REGRESSO», «SEM SINAL», «A SEGUNDA TEMPORADA», as rondas de `ORDER_HARD`, os interlúdios «MEMÓRIAS» e «A TORRE DO SOL», «A FINAL» e o epílogo «A LUZ DE VOLTA».
   - **Depois:** os 6 fillers (`FILLERS`: e1, e2, e3, g1, g2, g3) e as missões dos bairros (`DISTRICTS` e `city_episodes()`).
3. **Combates:** as batalhas jogam-se no jogo, e cada luta é também desenhada numa sequência de BD, que aparece **depois** da batalha. Cada ronda tem três partes, sempre separadas nos dados:
   - `antes`: a chegada, as falas e o desafio. Acaba no momento em que a luta vai começar;
   - `luta`: a sequência da luta, que acaba com a vitória do protagonista;
   - `depois`: a conversa e o que se segue.
   - A ordem dentro da luta é sempre: onde todos estão (plano geral) → o movimento → o impacto → a consequência.
   - Respeita as regras do jogo: a muralha de tijolos, a bola, a baliza, os golos e as habilidades de cada robô.
   - **O protagonista vence sempre na BD.** Quem perde a batalha no jogo volta a tentar; não desenhes derrotas nem finais alternativos. A única exceção é a ronda do HÉLIO (10), que segue o guião: o campeão ganha essa partida e ensina o BIT.
4. **Capítulo 1:** o BIT vai numa mota voadora (o guião diz «desligue os propulsores»). A mota já está na ficha do BIT.
5. **Armas:** fora das cenas de ação ficam recolhidas. O braço do BIT é mão e só vira canhão nas lutas.

**As fichas dos robôs, já feitas (o mais importante):**
1. **As 74 fichas a cores de Voltara são a referência fixa de todos os quadros:** 62 robôs e 12 variantes, em `docs/bd/fichas/` (ver os links no início):
   - `bit.png`, `agente.png` e `batida.png`;
   - `elenco/04-voltz.webp` a `elenco/74-atalho.webp`;
   - o índice (`docs/bd/fichas/README.md#elenco-completo`) liga cada ficha ao ID do guião.
2. **Não redesenhes nenhum robô nem refaças fichas.** Desenha cada quadro a partir da ficha do robô:
   - a mesma silhueta, as mesmas proporções e o mesmo número de peças;
   - as mesmas cores, marcas, números, armas e luzes, quadro após quadro;
   - antes de dar um quadro por bom, compara-o com a ficha e corrige o que mudou.
3. **As fichas cobrem o guião todo** (está verificado):
   - o BIT (0), os IDs 1 a 71 do catálogo, o AGENTE (-2) e o VOLTZ (-4, o `LOCUTOR`);
   - o NARRADOR (-1) só tem caixas de texto; `SCENE` (-3), `VERSUS` (-5) e `PAGE` (-6) não são personagens.
4. **A ficha ganha a qualquer outra imagem do repositório:** os cartões do hangar, os renders 3D e `docs/modelos/`.
   - O BIT da BD é o da ficha 01 (o esguio).
   - O GANCHO da BD é o da ficha 09, o de sempre. O GANCHO novo de `docs/modelos/gancho_novo` não entra na BD.
   - Nunca uses essas imagens nos quadros, nem desenhes por cima delas, nem partas de 3D.
5. **Os pontos em aberto** da lista de revisão do índice (`docs/bd/fichas/README.md#pontos-para-revisão`) resolvem-se comigo quando a cena chegar, sem mudares as fichas. Por exemplo:
   - a arma do MAGNUS na ronda 9 («Bazuca pronta.»);
   - a corrupção e a recuperação da cor;
   - os dedos da ÓRBITA DOURADA e do RAJADA.
6. **Uma só ficha nova, a 75: o BIT velho.**
   - É o BIT do jogo: `cast[0]` em `art/robots/roster.json`, com as peças `bit2_*`. O cartão `art/ui/cards/robots/cast_0.png` serve só de referência.
   - Fá-la no formato das outras fichas:
     - vistas de frente, de lado, de costas e a três quartos;
     - 6 expressões: calmo, contente, zangado, assustado, triste e determinado;
     - as mãos e a arma, recolhidas e em ação;
     - a paleta, as marcas (o «01») e a escala ao lado da ficha 01.
   - Guarda-a em `docs/bd/fichas/elenco/75-bit-velho.webp` e junta-a ao índice e ao registo. Mostra-ma e espera aprovação.
   - Só entra nos quadros quando eu pedir. O BIT da BD continua a ser o da ficha 01.
7. **Nunca uses o robô errado nem tapes uma lacuna com outro.** Se aparecer uma personagem sem ficha, para e pergunta-me.

**Cenários de Voltara (o mapa novo):**
1. **A cidade já está feita em 3D.** A bíblia é `docs/voltara/cidade.md` e as imagens estão em `docs/voltara/`:
   - `planta.jpg`: a planta vista de cima, com os nomes;
   - `geral-dia.jpg` e `geral-noite.jpg`: a cidade toda, de dia (Temporada 1) e de noite (Temporada 2);
   - `miniatura-*.jpg`: vistas inclinadas de cada zona;
   - `zonas/<lugar>.jpg` e `zonas/<lugar>-noite.jpg`: um plano de cada lugar e de cada arena, de dia e de noite.
2. **Os cenários seguem o mapa.** A geografia, o que fica ao lado de quê, as formas e as cores de cada lugar são os do mapa:
   - o mar a sul e a serra com neve a norte;
   - o rio a oeste da Baixa;
   - para lá da cidade: mais serras a norte, e mar com ilhas pequenas a sul;
   - a Avenida vai da praia ao estádio.

   Quando um quadro mostra o fundo, tem de bater com a planta. Por exemplo, da Avenida vê-se o estádio a norte e o mar a sul.
3. **Desenha à mão, em 2D, no estilo da BD.** As imagens do mapa são só referência de sítio, de forma e de cor. A regra é a das fichas: não as uses nos quadros, não desenhes por cima delas e não partas do 3D.
4. **Primeiro as fichas de cenário, uma por lugar,** antes dos quadros que o usam. Cada ficha tem:
   - um plano geral que situa o lugar e 2 ou 3 ângulos de onde a câmara vai estar nas cenas;
   - a versão de dia (Temporada 1) e a da Temporada 2: de noite, com néon e, nas arenas, o gémeo corrompido (Cidade Negra, Abismo Néon, Vale Corrompido, Aurora Sombria ou Eclipse Orbital);
   - a paleta e os pormenores fixos, que aparecem sempre iguais (por exemplo, a cruz verde da enfermaria, as zebras vermelhas e brancas do circuito e os guindastes laranja do porto);
   - um mapinha com o sítio marcado na planta.

   Guarda cada ficha em `docs/bd/cenarios/<lugar>/` (`ficha.webp`, `dia.webp` e `noite.webp`). Lista-as em `docs/bd/cenarios/README.md`, com as cenas que usam cada uma. Mostra-mas e espera aprovação antes dos quadros que as usam.
5. **Os lugares das cenas do guião:**

   | No guião | Na bíblia | Imagens de referência |
   |---|---|---|
   | «Posto Eclipse» (Prólogo) | O posto abandonado na serra, a noroeste | `zonas/posto-eclipse` |
   | «Avenida de Voltara · 19:42» (Cap. 1) | A Avenida, com a Esquadra do AGENTE | `zonas/avenida`, `zonas/esquadra`, `miniatura-baixa` |
   | A universidade (Cap. 1) | Universidade de Voltara | `zonas/universidade` |
   | «Casa do BIT · 21:15» (Cap. 2: o quarto) | Casa do BIT, perto da praia | `zonas/casa-do-bit` |
   | «Circuito Aurora · 09:00» (Cap. 3 e seguintes) | O circuito, as boxes e a enfermaria; a Arena Aurora flutua por cima | `zonas/circuito-aurora`, `zonas/boxes-e-enfermaria`, `zonas/arena-aurora` |
   | «Estádio de Voltara» | Estádio de Voltara | `zonas/estadio` |
   | «Centro de Voltara» | A Baixa | `miniatura-baixa`, `zonas/avenida` |
   | «Torre do Sol» (a casa do campeão) | A Torre do Sol, com a Coroa Solar no topo | `zonas/torre-do-sol`, `zonas/coroa-solar` |
   | As rondas | Cada arena no seu sítio: Oficina do Relógio, Baía do Farol, Mina Profunda, Laboratório de Cristal, Estufa Suspensa, Recife dos Ganchos, Observatório Lunar, Torre da Tempestade, Coroa Solar e Santuário Eclipse | `zonas/<arena>` |
   | As missões dos bairros | O bairro de cada bando (a bíblia diz que rivais estão em cada um) | `zonas/mercado`, `observatorio`, `central-eletrica`, `bairro-alto`, `ferro-velho`, `docas`, `torre-do-sol` (a Praça do Sol), `estufa`, `forja` e `avenida` |
   | Os fillers | A Oficina do Relógio, o Mercado, a Central Elétrica e o Porto | `zonas/oficina-do-relogio`, `mercado`, `central-eletrica`, `porto` |
6. **O espaço não aparece no mapa.** A Estação Orbital e o Santuário Eclipse ficam lá em cima, e chega-se lá pelo Porto Espacial, a sudoeste: rampas com foguetes. Mostra a partida no Porto Espacial só se o guião a pedir; não inventes viagens.
7. **Lugar novo ou dúvida sobre onde fica uma cena:** pergunta-me. Não inventes um sítio fora da planta.

**Estilo manga:**
- **Traço e cor:** traço de tinta a pena, de espessura variável (contorno mais grosso, detalhe fino), e manga a cores. Cor chapada com sombras em 2 ou 3 tons, retícula nas sombras fundas e brilhos no metal.
- **Ação com peso:** inércia, poeira, faíscas, fragmentos de tijolo e linhas de velocidade só quando há velocidade.
- **Nada infantil:** sem poses repetidas e sem efeitos exagerados em todos os quadros.
- **Emoção nos robôs:** vê-se na postura, na inclinação da cabeça, nas mãos e nas luzes; os olhos do ecrã seguem a ficha.
- **Cenários de Voltara:** saem das fichas de cenário (ver acima) e mantêm-se iguais de quadro para quadro na mesma cena. A hora do dia e a luz são as do guião: por exemplo, «Avenida de Voltara · 19:42» é ao fim da tarde.

**Câmara e montagem:**
- **Variar os planos com intenção:** plano geral para situar, plano médio para diálogo, grande plano para revelações, reações e momentos decisivos. Picado e contrapicado para poder ou fraqueza, plano holandês para tensão e contracampo por cima do ombro.
- **Continuidade:** respeita a regra dos 180°. Em cada cena, o BIT entra e avança sempre do mesmo lado. Mantém a continuidade de olhares e de direção do movimento entre quadros.
- **Diálogos:** alterna quem fala com a reação de quem ouve.
- **Movimento de câmara entre quadros:** aproxima ao longo da tensão, abre para a consequência e corta para o pormenor (a multa, o relógio, a bola a entrar).
- **Ritmo:** 2 a 4 quadros por ecrã. Quadros largos para situar, altos para quedas e saltos, e um quadro grande para o momento-chave de cada cena.

**Leitura no telemóvel:**
- Painéis grandes, de leitura vertical, ao alto (o ecrã de referência é 1080 × 2340).
- **Balões:** fáceis de ler, com letra grande (pelo menos 34 px a 1080 de largura) e caudas a apontar para quem fala.
- **Legendas:** a narração vai em caixas próprias.
- **Onomatopeias:** desenhadas no quadro e traduzíveis (por exemplo, «UIII-UUU!»).

**Entregas e organização:**
- **Desenho:**
  - cada quadro sai em desenho limpo, sem texto (`art/story/comic/<capítulo>/<ID>.webp`), e numa versão com balões para rever;
  - as páginas montadas vão em `docs/bd/paginas/<capítulo>/`;
  - as fichas de cenário vão em `docs/bd/cenarios/<lugar>/`.
- **ID de cada quadro:** `T1-C01-P01-Q03` (temporada, capítulo, página, quadro).
- **Falas e dados:** à parte, em `scripts/story/comic/<capítulo>.json`. Cada quadro tem:
  - o ID, o capítulo, a cena, os personagens e a parte da ronda (`antes`, `luta` ou `depois`);
  - o plano, a ação e a emoção;
  - o ficheiro do desenho;
  - os balões: quem fala, o texto curto, a fala original, a posição e o ponto da cauda.
- **Traduções:** os textos vão para `localization/translations.csv`, com as colunas pt, en, fr, es e it e as linhas com CRLF.
- **Cenas em falta:** assinala-as no registo `docs/bd/faltas.md`, sem 3D e sem o robô errado.

**Fases (com aprovação entre elas):**
1. **Fichas:**
   - estão feitas as 74 de `docs/bd/fichas/`; não voltes a esta fase;
   - falta só a ficha 75, do BIT velho: mostra-ma e espera aprovação;
   - o piloto não depende dela e pode avançar ao mesmo tempo.
2. **Piloto (começa aqui):**
   - primeiro, as fichas de cenário dos lugares do piloto: a Avenida de Voltara (com a Esquadra), a Universidade e o Circuito Aurora (com as boxes e a enfermaria);
   - o Cap. 1, «A MULTA», completo;
   - a luta de treino com a BATIDA do Cap. 3: as regras, a sequência da luta, `TRAINING_WON` e `TRAINING_AFTER`.

   Mostra as páginas, com os quadros numerados, e espera aprovação do traço, da leitura e do ritmo.
3. **O resto, capítulo a capítulo, pela ordem acima.** Mostra as páginas de cada capítulo antes de integrar.
4. **Integração no jogo (só depois de aprovado):**
   - **A História é BD, batalha e BD.** Não mudes as batalhas nem a ordem delas (`start_story`, `begin_story` e `finish_story` em `scripts/main.gd`): só trocas as vinhetas e as falas atuais pelas páginas novas. Reaproveita o leitor e o mapa existentes: `scripts/story/story_talk.gd`, `scripts/ui/voltara_3d.gd` (o mapa 3D; a parte comum está em `voltara_menu.gd` e o 2D de reserva em `voltara.gd`) e `reading_chapters` em `scripts/main.gd`. O leitor:
     - mostra as páginas na vertical;
     - desenha os balões por cima do desenho limpo, a partir do JSON e traduzidos com `tr()`;
     - avança com um toque;
     - tem o botão «Voltar ao mapa».
   - **O mapa 3D é a entrada do jogo (já feito, no `main`):** JOGAR abre-o e cada sítio começa o seu modo. Não mudes o mapa, a barra nem os sítios dos outros modos; a BD entra só nos passos da História e no botão CAPÍTULOS. Antes desta fase, junta o `main` ao teu ramo.
   - **Missões:** passam também a BD, batalha e BD. A relíquia ganha-se como hoje, ao vencer.
   - **Sem nada 3D nos ecrãs da História:** nem retratos (`art/story/faces`), nem cenários renderizados (`art/story/scenes`), nem cartões VS.
   - **No 15C:** reduz as imagens da BD em `tools/export_apk.sh`.

**Regras do repositório:**
- **Testes:** corre `python3 tools/run_tests.py` e atualiza os testes da História (`tests/regression/test_story_script.gd` e `test_story_lab.gd`). Acrescenta um teste para:
  - cada quadro ter desenho;
  - os balões estarem traduzidos;
  - cada ronda ter `antes`, `luta` e `depois`, e a luta acabar com a vitória (menos a do HÉLIO).
- **Commits:**
  - só com os ficheiros que mudaste;
  - nunca `docs/mockups/dobraveis/prompt-e-fontes.md`;
  - mensagens em português.
- **APK:** nenhum antes de eu aprovar as páginas.
