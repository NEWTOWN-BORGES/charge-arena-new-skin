# História em BD · Fichas e cenas em falta

**Fase 1 · 3 fichas em revisão, 71 por desenhar e nenhuma aprovada.** O plano inclui 74 fichas para 62 personagens e 12 variantes. Cada robô dos fillers e dos bairros terá uma ficha 2D própria. Cada estado corrompido também precisa de aprovação na ficha correspondente.

Os números de 0 a 71 identificam a mesma entrada no [catálogo](../../scripts/progression/skins.gd) e no [elenco](../../art/robots/roster.json). Usar a paleta dessa entrada e o cartão do hangar apenas como referência. Se faltar uma ficha aprovada, a cena fica pendente. Todos os desenhos serão feitos de raiz em 2D.

## Piloto e locutor

| Ficha | ID no [guião](../../scripts/story/story_script.gd) | Presença | Estado |
| --- | --- | --- | --- |
| BIT | 0 | T1 até à lição do HÉLIO, fillers e bairros. Inclui a mota voadora de «A MULTA». | [Em revisão](fichas/bit.png) |
| AGENTE | -2 | «A MULTA», confronto com MAGNUS em T2 e missões dos bairros | [Em revisão](fichas/agente.png) |
| BATIDA | 8 | Telefonema, treino e restantes cenas da T1, incluindo a ronda 4 | [Em revisão](fichas/batida.png) |
| VOLTZ | -4 (`LOCUTOR`) | Cerimónias e relatos nas duas temporadas | Por desenhar e aprovar |

O AGENTE e o VOLTZ têm [identificadores de estrada](../../tools/blender/story_portraits.py#L35) fora do catálogo. A [receita de cada modelo](../../scripts/presentation/robots.gd#L85) dá ao AGENTE 109 a pala inclinada e o pirilampo, e ao VOLTZ 106 a cabeça redonda, a parabólica e os olhos em anel. O narrador só tem caixas de texto.

## Temporadas · Fichas por desenhar e aprovar

As rondas seguem `ORDER` e `ORDER_HARD`. O número da ronda indica a posição na temporada. O número junto ao nome é o ID do modelo.

| Ronda | Temporada 1 | Temporada 2 · Estado corrompido |
| --- | --- | --- |
| 1 | 6 ROSCA | 11 MAGNUS |
| 2 | 1 SALVO | 17 ROSCA TURBO |
| 3 | 4 BIGORNA | 12 SALVO BLINDADO |
| 4 | 8 BATIDA (em revisão) | 15 BIGORNA DE FORJA |
| 5 | 3 BROTO | 14 BROTO SELVAGEM |
| 6 | 9 GANCHO | 20 GANCHO NEGRO |
| 7 | 2 ÓRBITA | 13 ÓRBITA DOURADA |
| 8 | 7 FAÍSCA | 18 FAÍSCA TEMPESTADE |
| 9 | 11 MAGNUS | 19 BATIDA NEON |
| 10 | 10 HÉLIO | 16 ECLIPSE RUBRO |
| 11 | 5 ECLIPSE | 21 HÉLIO POENTE |

- No prólogo, as sombras pertencem ao ECLIPSE 5 e ao MAGNUS 11. Na abertura da Taça, o ECLIPSE continua na sombra.
- **22 BIT DE ELITE** está por desenhar e aprovar. Surge durante a lição do HÉLIO, enfrenta o ECLIPSE na final da T1 e mantém esta forma durante a T2.
- **23 MAGNUS IMPERADOR** está por desenhar e aprovar. Só aparece quando a carapaça do MAGNUS 11 cai em `S2_AFTER_MAGNUS`. Nas recordações da primeira final ainda usa a carapaça.
- [A seleção dos rivais](../../scripts/main.gd#L732) e [o leitor](../../scripts/story/story_talk.gd#L235) mantêm o MAGNUS corrompido no modelo 11. Os outros dez rivais corrompidos usam os modelos 12 a 21. Prever também a recuperação da cor no estádio. Em «A LUZ DE VOLTA», o guião identifica a BATIDA NEON 19 e o HÉLIO POENTE 21.
- Falta confirmar a arma do MAGNUS 11 na ronda 9. A fala diz «Bazuca pronta.» e o catálogo indica «Manopla Imperial». A paleta de `cast[11]` é cinzenta e vermelha, apesar da descrição azul e dourada no catálogo.

## Fillers · 9 fichas por desenhar e aprovar

Nos três pares das Oficinas do Circuito, o segundo robô entra ao primeiro golo do BIT. Os três episódios seguintes decorrem no Porto de Voltara.

| ID | Episódio | Modelos por ordem de entrada |
| --- | --- | --- |
| e1 | Um segundo em falta | 24 NOVILÚNIO → 25 PENUMBRA |
| e2 | O fio cor-de-rosa | 26 UMBRA → 27 CORONA NEGRA |
| e3 | O último turno | 28 NADIR → 29 OCASO |
| g1 | Carga sem dono | 30 GRUMETE |
| g2 | A linha rasurada | 31 VIGIA |
| g3 | O coração do porto | 32 ESCAFANDRO |

## Bairros · 39 fichas por desenhar e aprovar

Cada missão de `city_episodes()` junta o BIT 0 e o AGENTE -2 ao rival indicado. O ID da missão é `city` seguido do número do rival. Em `DISTRICTS`, a chave do bando e o piloto que dá acesso à missão servem para organizar o mapa. A ficha a usar é a do membro da missão.

| Bairro | Bando | Missões e modelos |
| --- | --- | --- |
| Mercado | OS DESAFINADOS | city33 COMPASSO · city34 REFRÃO · city35 GRAVE · city36 AGUDO · city37 BATUQUE · city38 ESTRONDO · city39 REMIX |
| Observatório | OS SATÉLITES PERDIDOS | city40 COMETA · city41 APOGEU · city42 PERIGEU · city43 NEBULOSA · city44 ASTEROIDE · city45 ECLÍPTICA · city46 SATÉLITE |
| Central Elétrica | OS LADRÕES DE CORRENTE | city47 CENTELHA · city48 RELÂMPAGO · city49 CHISPA · city50 TROVÃO · city51 CURTO-CIRCUITO |
| Bairro Alto | OS COBRADORES | city52 DÍZIMO · city53 MURALHA · city54 TITÃ · city55 COLOSSO · city56 SINETE |
| Ferro-Velho | OS DESERTORES | city57 OBUS · city58 MORTEIRO · city59 RAJADA |
| Docas | O DESMANCHE | city60 PORCA · city61 ANILHA · city62 PARAFUSO |
| Praça do Sol | OS ALVORADAS | city63 ALVORADA · city64 ZÉNITE · city65 AURÉOLA |
| Estufa | OS ENXERTOS | city66 SEMENTE · city67 RAIZ |
| Forja | OS MALHADORES | city68 MALHO · city69 TENAZ |
| Avenida de Voltara | OS PROTÓTIPOS | city70 RASTO · city71 ATALHO |

## Cenas por ilustrar e aprovar

- [ ] **Piloto** — Capítulo 1 «A MULTA» completo. No capítulo 3, regras, treino com a BATIDA, `TRAINING_WON` e `TRAINING_AFTER`. O extra usa `TRAINING_LOST`.
- [ ] **Início da T1** — Prólogo «NAS SOMBRAS», capítulo 2 «UMA CHAMADA», restante capítulo 3 «O TREINO» e capítulo 4 «A TAÇA».
- [ ] **Rondas da T1** — Antes, luta e vitória das 11 rondas. «A OFICINA» após a ronda 3, «ENTRETANTO» após a 5, «A PROVA» após a 7 e a lição do HÉLIO (`teach`) após a 10. Epílogos «O CAMPEÃO» e «MAIS TARDE».
- [ ] **T2** — «O REGRESSO» inclui a primeira luta, com MAGNUS. Seguem-se `S2_AFTER_MAGNUS`, «SEM SINAL», «A SEGUNDA TEMPORADA» e as restantes dez rondas. «MEMÓRIAS» após a ronda 4 e «A TORRE DO SOL» após a 7. A ronda 11 inclui «A FINAL» e o epílogo «A LUZ DE VOLTA».
- [ ] **Episódios de Voltara** — Os seis fillers e as 39 missões acima, com a introdução, a sequência de ação e o desfecho de cada episódio. Nas missões, manter a condição e o valor definidos no guião.
- [ ] **Extras do mapa** — 68 finais alternativos, contando o treino, 22 rondas, seis fillers e 39 missões. Cada derrota ilustrada respeita as falas de `lost` e termina em «Voltar ao mapa».
