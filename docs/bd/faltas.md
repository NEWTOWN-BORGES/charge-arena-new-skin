# História em BD · Fichas e cenas em falta

**Referências do piloto aprovadas** — [Cenários](cenarios/README.md) da multa e do treino e [ficha 75 do BIT velho](fichas/elenco/75-bit-velho.webp). As [12 páginas do piloto](paginas/README.md) estão aprovadas. O piloto usa o BIT da ficha 01.

**Elenco de referência · 74 fichas.** O [índice ilustrado](fichas/README.md#elenco-completo) reúne 62 personagens e 12 variantes. Os nove robôs dos fillers e os 39 dos bairros têm ficha própria. Cada estado corrompido também precisa de aprovação na ficha correspondente.

Os números de 0 a 71 identificam a mesma entrada no [catálogo](../../scripts/progression/skins.gd) e no [elenco](../../art/robots/roster.json). Usar a paleta dessa entrada e o cartão do hangar apenas como referência. Se faltar uma ficha aprovada, a cena fica pendente. Os pontos de continuidade que faltam confirmar estão na [lista de revisão](fichas/README.md#pontos-para-revisão).

## Piloto e locutor

| Ficha | ID no [guião](../../scripts/story/story_script.gd) | Presença | Estado |
| --- | --- | --- | --- |
| BIT | 0 | T1 até à lição do HÉLIO, fillers e bairros. Inclui a mota voadora de «A MULTA». | [Usado no piloto aprovado](fichas/bit.png) |
| AGENTE | -2 | «A MULTA», confronto com MAGNUS em T2 e missões dos bairros | [Usado no piloto aprovado](fichas/agente.png) |
| BATIDA | 8 | Telefonema, treino e restantes cenas da T1, incluindo a ronda 4 | [Usado no piloto aprovado](fichas/batida.png) |
| VOLTZ | -4 (`LOCUTOR`) | Cerimónias e relatos nas duas temporadas | [Em revisão](fichas/elenco/04-voltz.webp) |

O AGENTE e o VOLTZ têm [identificadores de estrada](../../tools/blender/story_portraits.py#L35) fora do catálogo. A [receita de cada modelo](../../scripts/presentation/robots.gd#L85) dá ao AGENTE 109 a pala inclinada e o pirilampo, e ao VOLTZ 106 a cabeça redonda, a parabólica e os olhos em anel. O narrador só tem caixas de texto.

## Temporadas · Fichas em revisão

As rondas seguem `ORDER` e `ORDER_HARD`. O número da ronda indica a posição na temporada. O número junto ao nome é o ID do modelo.

| Ronda | Temporada 1 | Temporada 2 · Estado corrompido |
| --- | --- | --- |
| 1 | [6 ROSCA](fichas/elenco/05-rosca.webp) | [11 MAGNUS](fichas/elenco/12-magnus.webp) |
| 2 | [1 SALVO](fichas/elenco/06-salvo.webp) | [17 ROSCA TURBO](fichas/elenco/17-rosca-turbo.webp) |
| 3 | [4 BIGORNA](fichas/elenco/07-bigorna.webp) | [12 SALVO BLINDADO](fichas/elenco/18-salvo-blindado.webp) |
| 4 | [8 BATIDA](fichas/batida.png) | [15 BIGORNA DE FORJA](fichas/elenco/19-bigorna-de-forja.webp) |
| 5 | [3 BROTO](fichas/elenco/08-broto.webp) | [14 BROTO SELVAGEM](fichas/elenco/20-broto-selvagem.webp) |
| 6 | [9 GANCHO](fichas/elenco/09-gancho.webp) | [20 GANCHO NEGRO](fichas/elenco/21-gancho-negro.webp) |
| 7 | [2 ÓRBITA](fichas/elenco/10-orbita.webp) | [13 ÓRBITA DOURADA](fichas/elenco/22-orbita-dourada.webp) |
| 8 | [7 FAÍSCA](fichas/elenco/11-faisca.webp) | [18 FAÍSCA TEMPESTADE](fichas/elenco/23-faisca-tempestade.webp) |
| 9 | [11 MAGNUS](fichas/elenco/12-magnus.webp) | [19 BATIDA NEON](fichas/elenco/24-batida-neon.webp) |
| 10 | [10 HÉLIO](fichas/elenco/13-helio.webp) | [16 ECLIPSE RUBRO](fichas/elenco/25-eclipse-rubro.webp) |
| 11 | [5 ECLIPSE](fichas/elenco/14-eclipse.webp) | [21 HÉLIO POENTE](fichas/elenco/26-helio-poente.webp) |

- No prólogo, as sombras pertencem ao ECLIPSE 5 e ao MAGNUS 11. Na abertura da Taça, o ECLIPSE continua na sombra.
- **[22 BIT DE ELITE](fichas/elenco/15-bit-de-elite.webp)** está em revisão. Surge durante a lição do HÉLIO, enfrenta o ECLIPSE na final da T1 e mantém esta forma durante a T2.
- **[23 MAGNUS IMPERADOR](fichas/elenco/16-magnus-imperador.webp)** está em revisão. Só aparece quando a carapaça do MAGNUS 11 cai em `S2_AFTER_MAGNUS`. Nas recordações da primeira final ainda usa a carapaça.
- [A seleção dos rivais](../../scripts/main.gd#L732) e [o leitor](../../scripts/story/story_talk.gd#L235) mantêm o MAGNUS corrompido no modelo 11. Os outros dez rivais corrompidos usam os modelos 12 a 21. Prever também a recuperação da cor no estádio. Em «A LUZ DE VOLTA», o guião identifica a BATIDA NEON 19 e o HÉLIO POENTE 21.
- Falta confirmar a arma do MAGNUS 11 na ronda 9. A fala diz «Bazuca pronta.» e o catálogo indica «Manopla Imperial». A paleta de `cast[11]` é cinzenta e vermelha, apesar da descrição azul e dourada no catálogo.

## Fillers · 9 fichas em revisão

Nos três pares das Oficinas do Circuito, o segundo robô entra ao primeiro golo do BIT. Os três episódios seguintes decorrem no Porto de Voltara.

| ID | Episódio | Modelos por ordem de entrada |
| --- | --- | --- |
| e1 | Um segundo em falta | [24 NOVILÚNIO](fichas/elenco/27-novilunio.webp) → [25 PENUMBRA](fichas/elenco/28-penumbra.webp) |
| e2 | O fio cor-de-rosa | [26 UMBRA](fichas/elenco/29-umbra.webp) → [27 CORONA NEGRA](fichas/elenco/30-corona-negra.webp) |
| e3 | O último turno | [28 NADIR](fichas/elenco/31-nadir.webp) → [29 OCASO](fichas/elenco/32-ocaso.webp) |
| g1 | Carga sem dono | [30 GRUMETE](fichas/elenco/33-grumete.webp) |
| g2 | A linha rasurada | [31 VIGIA](fichas/elenco/34-vigia.webp) |
| g3 | O coração do porto | [32 ESCAFANDRO](fichas/elenco/35-escafandro.webp) |

## Bairros · 39 fichas em revisão

Cada missão de `city_episodes()` junta o BIT 0 e o AGENTE -2 ao rival indicado. O ID da missão é `city` seguido do número do rival. Em `DISTRICTS`, a chave do bando e o piloto que dá acesso à missão servem para organizar o mapa. A ficha a usar é a do membro da missão.

| Bairro | Bando | Missões e modelos |
| --- | --- | --- |
| Mercado | OS DESAFINADOS | [city33 COMPASSO](fichas/elenco/36-compasso.webp) · [city34 REFRÃO](fichas/elenco/37-refrao.webp) · [city35 GRAVE](fichas/elenco/38-grave.webp) · [city36 AGUDO](fichas/elenco/39-agudo.webp) · [city37 BATUQUE](fichas/elenco/40-batuque.webp) · [city38 ESTRONDO](fichas/elenco/41-estrondo.webp) · [city39 REMIX](fichas/elenco/42-remix.webp) |
| Observatório | OS SATÉLITES PERDIDOS | [city40 COMETA](fichas/elenco/43-cometa.webp) · [city41 APOGEU](fichas/elenco/44-apogeu.webp) · [city42 PERIGEU](fichas/elenco/45-perigeu.webp) · [city43 NEBULOSA](fichas/elenco/46-nebulosa.webp) · [city44 ASTEROIDE](fichas/elenco/47-asteroide.webp) · [city45 ECLÍPTICA](fichas/elenco/48-ecliptica.webp) · [city46 SATÉLITE](fichas/elenco/49-satelite.webp) |
| Central Elétrica | OS LADRÕES DE CORRENTE | [city47 CENTELHA](fichas/elenco/50-centelha.webp) · [city48 RELÂMPAGO](fichas/elenco/51-relampago.webp) · [city49 CHISPA](fichas/elenco/52-chispa.webp) · [city50 TROVÃO](fichas/elenco/53-trovao.webp) · [city51 CURTO-CIRCUITO](fichas/elenco/54-curto-circuito.webp) |
| Bairro Alto | OS COBRADORES | [city52 DÍZIMO](fichas/elenco/55-dizimo.webp) · [city53 MURALHA](fichas/elenco/56-muralha.webp) · [city54 TITÃ](fichas/elenco/57-tita.webp) · [city55 COLOSSO](fichas/elenco/58-colosso.webp) · [city56 SINETE](fichas/elenco/59-sinete.webp) |
| Ferro-Velho | OS DESERTORES | [city57 OBUS](fichas/elenco/60-obus.webp) · [city58 MORTEIRO](fichas/elenco/61-morteiro.webp) · [city59 RAJADA](fichas/elenco/62-rajada.webp) |
| Docas | O DESMANCHE | [city60 PORCA](fichas/elenco/63-porca.webp) · [city61 ANILHA](fichas/elenco/64-anilha.webp) · [city62 PARAFUSO](fichas/elenco/65-parafuso.webp) |
| Praça do Sol | OS ALVORADAS | [city63 ALVORADA](fichas/elenco/66-alvorada.webp) · [city64 ZÉNITE](fichas/elenco/67-zenite.webp) · [city65 AURÉOLA](fichas/elenco/68-aureola.webp) |
| Estufa | OS ENXERTOS | [city66 SEMENTE](fichas/elenco/69-semente.webp) · [city67 RAIZ](fichas/elenco/70-raiz.webp) |
| Forja | OS MALHADORES | [city68 MALHO](fichas/elenco/71-malho.webp) · [city69 TENAZ](fichas/elenco/72-tenaz.webp) |
| Avenida de Voltara | OS PROTÓTIPOS | [city70 RASTO](fichas/elenco/73-rasto.webp) · [city71 ATALHO](fichas/elenco/74-atalho.webp) |

## Cenas por ilustrar e aprovar

- [x] **[Piloto aprovado](paginas/README.md)** — Capítulo 1 «A MULTA» completo. No capítulo 3, regras, treino com a BATIDA, `TRAINING_WON` e `TRAINING_AFTER`. O extra usa `TRAINING_LOST`.
- [x] **[UMA CHAMADA](paginas/T1-C02/README.md)** — Montagem aprovada, com 6 páginas e 18 quadros. O BIT liga à BATIDA em alta-voz. A cena passa-se inteiramente em [casa do BIT](cenarios/casa-do-bit/ficha.webp).
- [ ] **[A TAÇA](paginas/T1-C04/README.md)** — 5 páginas e 15 quadros em revisão. O VOLTZ apresenta os dois rivais no [Estádio de Voltara](cenarios/estadio/ficha.webp). Na tribuna, o HÉLIO saúda a pista e o vulto fica na sombra.
- [x] **[NAS SOMBRAS](paginas/T1-C00/README.md)** — 3 páginas e 9 quadros aprovados. No [Posto Eclipse](cenarios/posto-eclipse/ficha.webp), as duas figuras permanecem em sombra.
- [ ] **Rondas da T1** — Antes, luta e vitória das 11 rondas. «A OFICINA» após a ronda 3, «ENTRETANTO» após a 5, «A PROVA» após a 7 e a lição do HÉLIO (`teach`) após a 10. Epílogos «O CAMPEÃO» e «MAIS TARDE».
- [ ] **T2** — «O REGRESSO» inclui a primeira luta, com MAGNUS. Seguem-se `S2_AFTER_MAGNUS`, «SEM SINAL», «A SEGUNDA TEMPORADA» e as restantes dez rondas. «MEMÓRIAS» após a ronda 4 e «A TORRE DO SOL» após a 7. A ronda 11 inclui «A FINAL» e o epílogo «A LUZ DE VOLTA».
- [ ] **Episódios de Voltara** — Os seis fillers e as 39 missões acima, com a introdução, a sequência de ação e o desfecho de cada episódio. Nas missões, manter a condição e o valor definidos no guião.
- [ ] **Extras do mapa** — 68 finais alternativos, contando o treino, 22 rondas, seis fillers e 39 missões. Cada derrota ilustrada respeita as falas de `lost` e termina em «Voltar ao mapa».

## Fichas de cenário por aprovar

- [ ] **[Baía do Farol](cenarios/baia-do-farol/ficha.webp)** — Dia para a ronda 2 do SALVO e Abismo Néon para a ronda 3 do SALVO BLINDADO. Rever os ângulos antes de desenhar a primeira página.

## Localizações por confirmar

- [ ] **Oficina do Relógio** — [Ficha da cobertura aprovada](cenarios/oficina-do-relogio/ficha.webp). A [bíblia de Voltara](../voltara/cidade.md) identifica a versão noturna como Cidade Negra e associa-lhe o ROSCA TURBO. Na ronda 2 da T2, o [guião](../../scripts/story/story_script.gd) atribui o Vale Corrompido ao ROSCA em `S2_WORLD`. Confirmar o local dessa luta antes de a desenhar. Na BD, o combate da T1 decorre no Estádio de Voltara por decisão de continuidade. A fala original do VOLTZ em `OPENING` fica preservada no JSON.
