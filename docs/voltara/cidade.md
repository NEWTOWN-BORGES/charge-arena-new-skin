# Voltara: a bíblia da cidade

A mesma referência serve o mapa 3D, os cenários da BD (o Codex) e, depois, o mapa no jogo.
As coordenadas estão em `tools/blender/voltara_layout.py`; o mapa 3D faz-se com
`tools/blender/voltara_mapa.py` (ver **Como gerar**, no fim).

## As imagens

- `planta.jpg`: a planta vista de cima, com os nomes. Os lugares estão a branco, as arenas a
  dourado e as regiões a azul.
- `geral-dia.jpg` e `geral-noite.jpg`: a cidade toda, de dia (Temporada 1) e de noite
  (Temporada 2).
- `miniatura-<vista>.jpg` (e `-noite`): vistas inclinadas, com profundidade de campo. São estas:
  - a Baixa e o estádio;
  - a praia com o Laboratório de Cristal;
  - a anomalia;
  - a zona industrial e o Ferro-Velho;
  - o oeste (a Cidadela, os campos e a floresta);
  - o NEXUS;
  - o Porto Espacial;
  - a Torre do Sol;
  - o Circuito Aurora.
- `zonas/<lugar>.jpg` e `zonas/<lugar>-noite.jpg`: um plano de cada lugar e de cada arena. Servem
  de referência aos cenários da BD.
- `nuvens-longe.jpg` e `nuvens-perto.jpg`: como as nuvens ficam em silhueta quando se faz zoom
  (o comportamento previsto para o jogo).

## A cidade num relance

Voltara é a cidade dos robôs: uma cidade costeira num vale, entre o mar e uma serra com neve.
O mapa é uma maquete quadrada de 1200 m de lado, cortada nos lados (vê-se a terra e o mar em
corte), com as nuvens por cima.

- **Sul:** o mar, a Praia de Voltara com a Marginal e as palmeiras, o porto com os guindastes e
  os navios. Ao largo, debaixo de água clara, ficam as arenas do fundo do mar.
- **Centro:** a Baixa, com os arranha-céus à volta da Avenida de Voltara, que vai da praia ao
  estádio.
- **Oeste:** o rio Volta, que desce da serra e desagua na Baía do Farol. Para lá do rio ficam o
  Bairro Alto (na colina), a Estufa, a Cidadela, os campos, a floresta e, junto ao mar, o Porto
  Espacial e o Farol.
- **Norte:** a Universidade, o Circuito Aurora e o Estádio de Voltara. Depois sobe a serra, com o
  Observatório no cume, a Mina Profunda, o Posto Eclipse e a anomalia de gravidade.
- **Leste:** a zona industrial, a Central Elétrica, a Forja, o Ferro-Velho e as Docas.
- **Nordeste:** a Torre do Sol com o campo de espelhos, o Posto Tático e o complexo NEXUS.
- **Céu:** a Arena Aurora flutua nas nuvens, por cima do Circuito Aurora.
- **O espaço não se vê.** Fica lá em cima, fora do mapa. Chega-se pelo Porto Espacial: cada mapa
  do espaço tem a sua rampa com um foguete.

Eixos: X para leste, Y para norte, Z para cima, em metros. (0, 0) fica na Avenida, a meio da
Baixa.

## As zonas e o que as distingue

| Zona | Onde | Como é |
|---|---|---|
| Baixa | (-95..190, -60..150) | Torres de vidro e de betão, mais altas no meio (até à Cidade Alta, 158 m). Ruas em grelha, passeios, candeeiros, carros. |
| Avenida de Voltara | x = 40, da praia (y -178) ao estádio (y 232) | Avenida larga com placa central de relva e árvores. É a avenida da multa. |
| Mercado | (90..230, -175..-70) | A parte velha junto à praia: prédios baixos de cores quentes, telhados de telha, bancas com toldos às riscas na praça. |
| Bairro Alto | (-215..-30, 15..140), numa colina | Casinhas de 2 a 4 andares em cores vivas (branco, amarelo, rosa, azul), telhados de telha, calçada clara. |
| Praia Oeste | (-250..-20, -170..-75) | Moradias com jardim e piscina, perto da praia. Aqui fica a Casa do BIT. |
| Estufa | (-270..-150, -75..10) | Estufas de vidro em fila e o jardim botânico. |
| Docas | (240..590, -215..-120) | Armazéns, pilhas de contentores, guindastes laranja no cais, três molhes e o quebra-mar com farolim verde. |
| Central Elétrica | (300..420, -95..20) | Duas torres de arrefecimento, chaminés às riscas, transformadores e os postes com os **cabos amarelos** que vão para oeste. |
| Forja | (420..590, -120..-20) | Naves escuras, chaminés com brasa no topo, montes de escória a brilhar. |
| Zona Industrial | (240..420, -20..95) | Naves com telhado em dente de serra, depósitos, chaminés. Aqui fica a Torre da Tempestade. |
| Universidade | (-110..40, 140..215) | Campus com o edifício principal de colunas e cúpula verde, relvados e árvores. |
| Campos | oeste, (-600..-340, -180..60) | Retalhos de searas amarelas, verdes e castanhas, com o Posto Terrestre. |
| Floresta | noroeste, (-600..-260, 60..360) | Floresta densa com trilhos e a arena da Floresta do Castle Siege numa clareira. |
| Serra | norte, y > 300 | Picos com neve acima dos 118 m, pinheiros nas encostas, a estrada do Observatório em ziguezague. |
| Anomalia | cratera em (165, 455), raio 115 | Chão escuro arroxeado com fendas que brilham (ciano). Ilhas de terra a flutuar, cascatas que caem para cima, anéis de luz no ar. |

## As arenas, cada uma no seu sítio

Peça é o mundo do jogo exportado para o mapa. À noite (Temporada 2), cada arena troca pelo seu
gémeo corrompido, que vem a seguir à seta.

| Arena | Peça (dia → noite) | Sítio (x, y) | Altura | Rivais (Temporada 1 / Temporada 2) |
|---|---|---|---|---|
| Oficina do Relógio | cidade → cidade_negra | (95, -55) | No topo da torre do relógio, a 68 m | ROSCA / ROSCA TURBO |
| Baía do Farol | oceano → abismo_neon | (-380, -330) | No fundo da baía, a -6 m | SALVO / SALVO BLINDADO |
| Mina Profunda | terra → vale_corrompido | (-430, 392) | No fundo da mina a céu aberto | BIGORNA / BIGORNA DE FORJA |
| Laboratório de Cristal | oceano → abismo_neon | (20, -335) | No fundo do mar, ao largo da praia, a -8 m | BATIDA / BATIDA NEON |
| Estufa Suspensa | terra → vale_corrompido | (105, 425) | Ilha a flutuar na anomalia, a 120 m, com cúpula geodésica | BROTO / BROTO SELVAGEM |
| Recife dos Ganchos | oceano → abismo_neon | (430, -345) | No recife ao largo do porto, a -7 m | GANCHO / GANCHO NEGRO |
| Observatório Lunar | orbita → eclipse_orbital | (-30, 455) | No cume, ao lado do Observatório | ÓRBITA / ÓRBITA DOURADA |
| Torre da Tempestade | cidade → cidade_negra | (300, 40) | No topo da torre de treliça, a 105 m, com para-raios e relâmpagos | FAÍSCA / FAÍSCA TEMPESTADE |
| Coroa Solar | orbita → eclipse_orbital | (275, 195) | A coroa dourada no topo da Torre do Sol, a 122 m | MAGNUS e HÉLIO / MAGNUS IMPERADOR e HÉLIO POENTE |
| Santuário Eclipse | orbita → eclipse_orbital | rampa em (-505, -272) | No espaço (pelo Porto Espacial) | ECLIPSE / ECLIPSE RUBRO |
| Estação Orbital | orbita → eclipse_orbital | rampa em (-562, -262) | No espaço (pelo Porto Espacial) | — |
| Arena Aurora | aurora → aurora_sombria | (-90, 300) | Convés a flutuar a 150 m, por cima do Circuito Aurora, com um feixe de luz até ao chão | — |
| Cidade Alta | cidade → cidade_negra | (115, 80) | No topo do arranha-céu mais alto, a 158 m | — |
| Posto Terrestre | terra → vale_corrompido | (-480, -120) | Nos campos | — |
| Ilha Jardim | jardim | (40, 530) | Ilha a flutuar a 150 m, ao pé do cume | — |
| Ferro-Velho (MATA-MATA) | brawl_scrapyard | (480, 60) | No chão, na zona industrial | — |
| Floresta (Castle Siege) | siege_floresta | (-525, 170) | Clareira na floresta | — |
| Ilhas (Castle Siege) | siege_ilhas | (265, 430) | A flutuar na anomalia, a 92 m | — |
| Submarina (Castle Siege) | siege_submarina | (190, -450) | No fundo do mar, a -11 m | — |
| Espaço (Castle Siege) | siege_espaco | rampa em (-448, -262) | No espaço (pelo Porto Espacial) | — |
| NEXUS (Castle Siege) | nexus | (470, 335) | O complexo militar vedado | — |
| Treino (Castle Siege) | siege_treino | (525, 205) | No chão, junto ao NEXUS | — |
| Posto Tático (Castle Siege) | (feito no mapa) | (335, 335) | Campo de ensaio cinzento com três corredores e os dois castelos | — |
| Cidadela (Castle Siege) | (feito no mapa) | (-350, 70) | Forte em estrela, na margem oeste do rio, com o castelo azul e o vermelho | — |

## Os lugares da História

| Lugar | Sítio (x, y) | Como é |
|---|---|---|
| Casa do BIT | (-150, -118) | Moradia creme com telhado de telha, garagem azul-clara e um painel solar. |
| Universidade de Voltara | (-40, 178) | Edifício de colunas com frontão e cúpula verde. |
| Avenida de Voltara | x = 40 | A avenida da multa (Capítulo 1). |
| Esquadra | (72, 12) | Edifício branco com uma faixa azul, na Avenida. Aqui está o AGENTE. |
| Circuito Aurora | (-90, 298) | A pista de treino: asfalto, zebras vermelhas e brancas e a meta em xadrez. A Arena Aurora flutua por cima. |
| Oficinas do Circuito | (-110, 247) | As boxes na reta da meta, com a torre de controlo de vidro. |
| Enfermaria do Circuito | (-32, 247) | Edifício branco com uma cruz verde no telhado (onde a BATIDA trabalha). |
| Estádio de Voltara | (105, 280) | Estádio oval com bancadas às cores (verde-água e laranja), cobertura branca e torres de luz. Aqui está o VOLTZ. |
| Torre do Sol | (275, 195) | A casa do campeão: torre solar branca no meio de um campo de espelhos, com o recetor dourado e a Coroa Solar no topo. |
| Estação Central | (200, 120) | Cobertura de vidro em abóbada sobre as linhas, com o edifício da estação a sul. |
| Porto | (420, -230) | O cais, os guindastes e os navios de carga. |
| Farol | (-482, -420) | Farol às riscas vermelhas e brancas na ponta do cabo, com a casa do faroleiro. |
| Porto Espacial | (-505, -228) | Três rampas com torres de lançamento vermelhas e foguetes, o edifício de montagem, o controlo da missão com antenas e um foguete a descolar com o rasto de fumo. |
| Posto Eclipse | (-540, 478) | O posto abandonado na serra: muros partidos, uma torre e uma única luz roxa acesa (o Prólogo). |
| Anomalia | (165, 455) | Ver as zonas. |

## Os bairros das missões e os rivais

Os rivais das missões estão de pé na praça do seu bairro, em cima de um pedestal com um anel
vermelho. Os chefes da História têm o anel laranja e os amigos (o BIT, o AGENTE e o VOLTZ), azul.
No mapa, os robôs estão 5 vezes maiores do que o real, como peças de um jogo de tabuleiro; nas
cenas da BD têm a escala das fichas.

| Bairro | Sítio (x, y) | Bando | Rivais |
|---|---|---|---|
| Mercado | (150, -120) | OS DESAFINADOS | COMPASSO, REFRÃO, GRAVE, AGUDO, BATUQUE, ESTRONDO, REMIX |
| Observatório | (-62, 470) | OS SATÉLITES PERDIDOS | COMETA, APOGEU, PERIGEU, NEBULOSA, ASTEROIDE, ECLÍPTICA, SATÉLITE |
| Central Elétrica | (360, -40) | OS LADRÕES DE CORRENTE | CENTELHA, RELÂMPAGO, CHISPA, TROVÃO, CURTO-CIRCUITO |
| Bairro Alto | (-120, 75) | OS COBRADORES | DÍZIMO, MURALHA, TITÃ, COLOSSO, SINETE |
| Ferro-Velho | (480, 60) | OS DESERTORES | OBUS, MORTEIRO, RAJADA |
| Docas | (400, -165) | O DESMANCHE | PORCA, ANILHA, PARAFUSO |
| Praça do Sol | (275, 195) | OS ALVORADAS | ALVORADA, ZÉNITE, AURÉOLA |
| Estufa | (-210, -35) | OS ENXERTOS | SEMENTE, RAIZ |
| Forja | (500, -75) | OS MALHADORES | MALHO, TENAZ |
| Avenida | (40, -120) | OS PROTÓTIPOS | RASTO, ATALHO |

Os episódios extra aparecem na Oficina do Relógio (NOVILÚNIO, PENUMBRA), no Mercado (UMBRA,
CORONA NEGRA), na Central Elétrica (NADIR, OCASO) e no Porto (GRUMETE, VIGIA, ESCAFANDRO).

## Caminhos

- **Estradas:** a Avenida de Voltara; a Marginal ao longo da praia; a Avenida do Rio (para oeste,
  com ponte sobre o rio); a Avenida do Porto (para leste); a Estrada do Norte (do estádio à Torre
  do Sol e ao NEXUS); a Estrada do Farol; a Estrada dos Campos (até ao Porto Espacial); a Estrada
  do Ferro-Velho.
- **Montanha:** a Estrada do Observatório em ziguezague até ao cume; a Estrada da Anomalia até à
  borda da cratera; a Estrada da Mina e a Estrada Velha até ao Posto Eclipse.
- **Trilhos:** na floresta, ao glaciar e ao Posto Terrestre.
- **Comboio:** do porto, pela zona industrial, à Estação Central; atravessa o rio numa ponte de
  ferro vermelha e entra num túnel na serra, a oeste.

## A Temporada 2: a mesma cidade à noite

Na Temporada 2, o mapa é a mesma cidade à noite.

- As janelas acendem-se ao acaso e os candeeiros e o néon ficam acesos.
- As arenas trocam pelos gémeos corrompidos:
  - Cidade Negra no lugar das arenas da cidade;
  - Abismo Néon no fundo do mar;
  - Vale Corrompido no lugar das arenas de terra;
  - Aurora Sombria nas nuvens;
  - Eclipse Orbital no Observatório e na Coroa Solar.
- As fendas da anomalia brilham.
- Os rivais são os da Temporada 2: SALVO BLINDADO, ROSCA TURBO, GANCHO NEGRO e os outros. Em
  casa está o BIT DE ELITE.

## No jogo (fase 2, depois de aprovares as imagens)

- **Câmara:** vista de cima, como nas arenas. Arrasta-se com o dedo e faz-se zoom com dois dedos
  (e com o rato).
- **Tocar** num rival, numa arena ou num lugar faz o mesmo que hoje: ler o capítulo, abrir a
  lista do bando ou jogar. O Porto Espacial abre os mapas do espaço.
- **Nuvens:**
  - passam devagar de um lado para o outro;
  - com o zoom ficam mais transparentes;
  - no zoom máximo não desaparecem: fica só a silhueta, a dizer que ali há uma nuvem.
  - No A15 e no 15C vão menos nuvens e mais simples, para não pesar.
- **Zonas ainda fechadas:** ficam tapadas por nuvens, como a névoa de hoje.
- **Telemóveis:** peças por zona, árvores e carros em instâncias e uma versão leve para o A15 e o
  15C.

## Como gerar

```
# As peças do jogo (as arenas e os robôs), uma vez:
godot --headless --path . -s tools/export_voltara_pieces.gd -- mundos aurora terra oceano orbita cidade cidade_negra aurora_sombria vale_corrompido abismo_neon eclipse_orbital
godot --headless --path . -s tools/export_voltara_pieces.gd -- robos 0 1 2 … 71 109 106

# As imagens (de dia e de noite):
python3 tools/blender/voltara_mapa.py -- render docs/voltara geral baixa praia … [--noite] [--amostras N] [--px L]
python3 tools/blender/voltara_mapa.py -- vistas      # a lista das vistas
python3 tools/blender/voltara_mapa.py -- blend voltara.blend [--noite]
```
