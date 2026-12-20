# Prompt para o Codex: a BD manga do modo História, de raiz

Copia o texto abaixo para o Codex.

**Projeto:** Charge Arena, um jogo Godot 4.7 no GitHub: `NEWTOWN-BORGES/charge-arena-new-skin`, ramo `main`. Clona o repositório, lê `docs/bd/plano-bd.md` e `scripts/story/story_script.gd`, e trabalha num ramo novo, por exemplo `codex/bd-manga`.

**Objetivo:** transformar todo o modo História numa banda desenhada digital em estilo manga, 100% ilustrada em 2D e desenhada de raiz. O jogador lê e acompanha a história; não há combates jogáveis na História.
- Os outros modos do jogo não mudam (o jogo original, o Castle Siege, o MATA-MATA, o ranqueado e o estilo BD das opções).
- Não reutilizes as 40 vinhetas atuais (`art/story/panels/`) nem nenhuma imagem antiga da História: redesenha tudo.

**Regras de conteúdo:**
1. **O guião é a fonte:** `scripts/story/story_script.gd`.
   - Mantém a ordem dos capítulos, os acontecimentos, as falas, as personalidades e os desfechos.
   - Adapta cada fala a balões curtos em português de Portugal, sem mudar o sentido. Guarda a fala original ao lado, nos dados.
   - Não inventes enredo para tapar lacunas.
2. **Os capítulos, por esta ordem:**
   - **Temporada 1:** Prólogo «NAS SOMBRAS»; Cap. 1 «A MULTA»; Cap. 2 «UMA CHAMADA»; Cap. 3 «O TREINO», com a luta de treino com a BATIDA; Cap. 4 «A TAÇA».
   - **As 11 rondas da Temporada 1:** ROSCA, SALVO, BIGORNA, BATIDA, BROTO, GANCHO, ÓRBITA, FAÍSCA, MAGNUS, HÉLIO e ECLIPSE. Cada uma com o antes, a vitória e a derrota, os interlúdios (A OFICINA, ENTRETANTO, A PROVA) e a lição do HÉLIO.
   - **Epílogos da Temporada 1:** «O CAMPEÃO» e «MAIS TARDE».
   - **Temporada 2:** «O REGRESSO», «SEM SINAL», «A SEGUNDA TEMPORADA», as rondas de `ORDER_HARD`, os interlúdios «MEMÓRIAS» e «A TORRE DO SOL», «A FINAL» e o epílogo «A LUZ DE VOLTA».
   - **Depois:** os 6 fillers (`FILLERS`: e1, e2, e3, g1, g2, g3) e as missões dos bairros (`DISTRICTS` e `city_episodes()`).
3. **Combates:** cada luta vira uma sequência de BD.
   - A ordem é sempre: onde todos estão (plano geral) → o movimento → o impacto → a consequência.
   - Respeita as regras do jogo: a muralha de tijolos, a bola, a baliza, os golos e as habilidades de cada robô.
   - A vitória segue a história oficial. A derrota (as falas "lost") é um final alternativo ilustrado, em páginas extra no mapa de Voltara, que acaba em «Voltar ao mapa».
4. **Capítulo 1:** o BIT vai numa mota voadora (o guião diz «desligue os propulsores»). Desenha a mota na ficha do BIT.
5. **Armas:** fora das cenas de ação ficam recolhidas. O braço do BIT é mão e só vira canhão nas lutas.

**Consistência dos robôs, peça a peça (o mais importante):**
1. **Antes de qualquer quadro, faz uma ficha de personagem para cada robô.** Começa pelos do piloto: o BIT, o AGENTE e a BATIDA. Cada ficha leva:
   - vistas de frente, de lado, de costas e a três quartos;
   - 6 expressões nos olhos do ecrã: calmo, contente, zangado, assustado, triste e determinado;
   - as mãos e a arma, nos estados recolhido e em ação;
   - a paleta com os códigos de cor, as marcas e os números (o «01» do BIT, por exemplo), as luzes e a escala ao lado do BIT.
2. **Os dados de cada robô vêm do jogo.**
   - Cores por papel em `art/robots/roster.json` (palette); nomes em `scripts/progression/skins.gd` (`CATALOG`).
   - Usa os cartões do hangar (`art/ui/cards/robots/cast_N.png`) só como referência para tirar a silhueta, as proporções, as armas e as marcas.
   - Nunca uses essas imagens nos quadros, nem desenhes por cima delas, nem partas de 3D.
3. **As fichas aprovadas são a referência fixa de todos os quadros:**
   - a mesma silhueta, as mesmas proporções e o mesmo número de peças;
   - as mesmas cores, marcas, armas e luzes, quadro após quadro;
   - antes de dar um quadro por bom, compara-o com a ficha e corrige o que mudou.
4. **Nunca uses o robô errado nem tapes uma lacuna com outro.** Se faltar a ficha de um robô, faz a ficha e espera aprovação.

**Estilo manga:**
- **Traço e cor:** traço de tinta a pena, de espessura variável (contorno mais grosso, detalhe fino), e manga a cores. Cor chapada com sombras em 2 ou 3 tons, retícula nas sombras fundas e brilhos no metal.
- **Ação com peso:** inércia, poeira, faíscas, fragmentos de tijolo e linhas de velocidade só quando há velocidade.
- **Nada infantil:** sem poses repetidas e sem efeitos exagerados em todos os quadros.
- **Emoção nos robôs:** vê-se na postura, na inclinação da cabeça, nas mãos e nas luzes; os olhos do ecrã seguem a ficha.
- **Cenários de Voltara:** coerentes de quadro para quadro na mesma cena: a avenida, a casa do BIT, o Circuito Aurora, o estádio, a enfermaria, o porto e a Torre do Sol. A hora do dia e a luz são as do guião (por exemplo, «Avenida de Voltara · 19:42» é ao fim da tarde).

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
  - as páginas montadas vão em `docs/bd/paginas/<capítulo>/`.
- **ID de cada quadro:** `T1-C01-P01-Q03` (temporada, capítulo, página, quadro).
- **Falas e dados:** à parte, em `scripts/story/comic/<capítulo>.json`. Cada quadro tem:
  - o ID, o capítulo, a cena, os personagens e o desfecho (oficial ou derrota);
  - o plano, a ação e a emoção;
  - o ficheiro do desenho;
  - os balões: quem fala, o texto curto, a fala original, a posição e o ponto da cauda.
- **Traduções:** os textos vão para `localization/translations.csv`, com as colunas pt, en, fr, es e it e as linhas com CRLF.
- **Cenas em falta:** assinala-as numa lista (`docs/bd/faltas.md`), sem 3D e sem o robô errado.

**Fases (com aprovação entre elas):**
1. **Fichas:** do BIT (com a mota voadora), do AGENTE e da BATIDA. Mostra-mas e espera aprovação.
2. **Piloto:**
   - o Cap. 1, «A MULTA», completo;
   - a luta de treino com a BATIDA do Cap. 3: as regras, a sequência da luta, `TRAINING_WON` e `TRAINING_AFTER`;
   - o final alternativo `TRAINING_LOST`.

   Mostra as páginas, com os quadros numerados, e espera aprovação do traço, da leitura e do ritmo.
3. **O resto, capítulo a capítulo, pela ordem acima.** Mostra as páginas de cada capítulo antes de integrar.
4. **Integração no jogo (só depois de aprovado):**
   - **A História passa a só leitura.** Reaproveita o leitor e o mapa existentes: `scripts/story/story_talk.gd`, `scripts/ui/voltara.gd` e `reading_chapters` em `scripts/main.gd`. O leitor:
     - mostra as páginas na vertical;
     - desenha os balões por cima do desenho limpo, a partir do JSON e traduzidos com `tr()`;
     - avança com um toque;
     - tem o botão «Voltar ao mapa».
   - **Derrotas e missões:** as derrotas ficam como extras no mapa. As missões passam a BD, e ler o episódio desbloqueia a relíquia (a caderneta e a Platina contam a leitura).
   - **Sem nada 3D nos ecrãs da História:** nem retratos (`art/story/faces`), nem cenários renderizados (`art/story/scenes`), nem cartões VS.
   - **No 15C:** reduz as imagens da BD em `tools/export_apk.sh`.

**Regras do repositório:**
- **Testes:** corre `python3 tools/run_tests.py` e atualiza os testes da História (`tests/regression/test_story_script.gd` e `test_story_lab.gd`). Acrescenta um teste para:
  - cada quadro ter desenho;
  - os balões estarem traduzidos;
  - a História não lançar partidas.
- **Commits:**
  - só com os ficheiros que mudaste;
  - nunca `docs/mockups/dobraveis/prompt-e-fontes.md`;
  - mensagens em português.
- **APK:** nenhum antes de eu aprovar as páginas.
