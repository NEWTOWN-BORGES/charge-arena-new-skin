# Charge Arena · Robôs de Voltara

**74 modelos de referência e [uma ficha adicional](elenco/75-bit-velho.webp) aprovada.** O BIT segue a versão esguia escolhida para a BD. O AGENTE conserva o desenho inicial. Cada modelo inclui quatro vistas, seis expressões, mãos, arma, paleta e comparação à escala. O [registo da História](../faltas.md) inclui os modelos das duas temporadas, dos fillers e dos bairros.

As fichas do piloto servem de referência de estilo. Os outros 71 desenhos foram criados com o gerador de imagens do ChatGPT. Os cartões do hangar serviram de referência para identificar cada robô. O VOLTZ e o AGENTE partilham a família de estrada do jogo. O VOLTZ usa a configuração 106, com cabeça redonda, parabólica e olhos em anel.

[Ver o índice das 74 fichas](#elenco-completo)

## Piloto

| Robô | Referência do jogo | Pormenores para conferir |
| --- | --- | --- |
| [BIT](bit.png) | [Cartão do hangar](../../../art/ui/cards/robots/cast_0.png) · `cast[0]` | Antena do lado da lente, «01» à esquerda do peito e atrás da cabeça, tampa verde com aviso amarelo nas costas. |
| [AGENTE](agente.png) | [Identidade da personagem](../../../tools/blender/story_portraits.py) · `STATION_SKIN + 9` | Pala inclinada, pirilampo, ombros arredondados e mochila. Sem boca nem número de piloto. |
| [BATIDA](batida.png) | [Cartão do hangar](../../../art/ui/cards/robots/cast_8.png) · `cast[8]` | Monitor sem boca, touca, estetoscópio, peito em cápsula, traçado cardíaco e dois frascos nas costas. |

## Cores e proporções

As cores de base vêm de [roster.json](../../../art/robots/roster.json). [Robots.colors](../../../scripts/presentation/robots.gd) resolve os campos vazios. O BIT usa o jade `#72DDC6` dos [cartões do hangar](../../../tools/render_robot_cards.gd). O AGENTE usa o azul `#3B6FE0` da variante de estrada 109. A BATIDA mantém o vermelho da carcaça e a luz menta, independentemente da equipa.

A comparação usa a altura total das peças visíveis em repouso, das solas ao ponto mais alto. As medidas vêm dos modelos do jogo abertos no Godot 4.7.2, com a escala aplicada pelo próprio jogo. A medição inclui a antena do BIT, o pirilampo do AGENTE e a touca da BATIDA. As vistas individuais de cada ficha ocupam o espaço de desenho disponível. A comparação entre personagens está na faixa inferior.

| Modelo | Altura no jogo em unidades do Godot | Em relação ao BIT |
| --- | ---: | ---: |
| BIT · `bit2_head` | 2,2509 | 100 % |
| AGENTE · `head_slant` | 2,0620 | 91,6 % |
| BATIDA · `batida13_head` | 1,9014 | 84,5 % |

Os desenhos seguem as escolhas de revisão para a BD. O BIT tem pernas mais compridas e ombros mais estreitos do que no jogo. O AGENTE mantém a cabeça mais pequena e o pirilampo vermelho da primeira proposta. A observação no Godot serviu para comparar alturas e identificar peças. As ilustrações foram desenhadas em 2D, sem sobrepor o traço a imagens do jogo.

## Continuidade

- Em «A MULTA», o BIT conduz com as duas mãos. A mota voadora é uma proposta para a indicação «desligue os propulsores» do [guião](../../../scripts/story/story_script.gd). O AGENTE usa a sirene e mantém a arma recolhida.
- O [mecanismo do BIT](../../../art/robots/rigs.json) fecha a mão direita, recolhe-a, prolonga o cano em duas secções e abre quatro pétalas. A esquerda continua livre. O BIT de série ainda não tem o Raio de Elite.
- A [arma da BATIDA](../../../scripts/progression/skins.gd) é a Seringa de Choque. As mãos em repouso da BATIDA e do AGENTE são propostas de adaptação para a BD. O jogo não especifica a transformação destes dois braços.

## Elenco completo

O número da ficha indica a posição no caderno. O ID corresponde ao guião. As alturas referem-se ao modelo do jogo em repouso, incluindo os acessórios. Nos modelos suspensos, a medida exclui a distância ao chão. Os olhos, as mãos abertas e o mecanismo da arma são propostas de interpretação para a BD e aguardam aprovação.

### O piloto e a Taça

Piloto, locutor e primeira temporada

| Ficha | Robô | ID | Altura face ao BIT | Identificação |
| ---: | --- | ---: | ---: | --- |
| 01 | [BIT](bit.png) | 0 | 100 % | A antena fica do lado da lente. O «01» repete-se atrás da cabeça e à esquerda do peito. |
| 02 | [AGENTE](agente.png) | -2 | 91,6 % | Pala azul, pirilampo vermelho e luz triangular no peito. O ecrã não tem boca. |
| 03 | [BATIDA](batida.png) | 8 | 84,5 % | O estetoscópio passa sobre a cápsula. Dois frascos acesos acompanham a mochila. |
| 04 | [VOLTZ](elenco/04-voltz.webp) | -4 | 94 % | A parabólica assenta na cabeça oval. Dois anéis violeta iluminam o ecrã. |
| 05 | [ROSCA](elenco/05-rosca.webp) | 6 | 75,5 % | A lanterna fica acima dos óculos. Duas faixas amarelas atravessam o fato-macaco. |
| 06 | [SALVO](elenco/06-salvo.webp) | 1 | 91,6 % | O losango luminoso marca a placa sem rosto. O casulo abre no ombro direito. |
| 07 | [BIGORNA](elenco/07-bigorna.webp) | 4 | 79,9 % | O visor fica entre faixas de perigo. A chapa «03» e as lagartas identificam o casco. |
| 08 | [BROTO](elenco/08-broto.webp) | 3 | 84,2 % | O rebento fica entre as folhas laterais. O vaso prende-se às costas. |
| 09 | [GANCHO](elenco/09-gancho.webp) | 9 | 73,9 % | Uma só vigia dourada, luneta lateral e âncora no cinto de corda. |
| 10 | [ÓRBITA](elenco/10-orbita.webp) | 2 | 91,6 % | Duas luas no anel da cintura, capacete esférico e três indicadores no peito. |
| 11 | [FAÍSCA](elenco/11-faisca.webp) | 7 | 103,2 % | Uma antena em ziguezague, cintura de bobina e pernas articuladas com garras. |
| 12 | [MAGNUS](elenco/12-magnus.webp) | 11 | 89,6 % | A pala esconde os olhos vermelhos entre os ombros. O «10» marca o peito cinzento. |
| 13 | [HÉLIO](elenco/13-helio.webp) | 10 | 98,6 % | O medalhão do peito, o escudo e o cinto repetem o sol. As asas fecham nas costas. |
| 14 | [ECLIPSE](elenco/14-eclipse.webp) | 5 | 100,7 % | A coroa do eclipse enquadra o elmo. A capa rasgada repete o círculo do peito. |
| 15 | [BIT DE ELITE](elenco/15-bit-de-elite.webp) | 22 | 101,2 % | A lente e o «01» mantêm-se. Há uma crista de ouro, um sol no peito e asas de luz. |

### O regresso

Segunda temporada · MAGNUS da primeira ronda na ficha 12

| Ficha | Robô | ID | Altura face ao BIT | Identificação |
| ---: | --- | ---: | ---: | --- |
| 16 | [MAGNUS IMPERADOR](elenco/16-magnus-imperador.webp) | 23 | 113 % | A estrela de cinco pontas fica entre os dois estandartes atrás da coroa. |
| 17 | [ROSCA TURBO](elenco/17-rosca-turbo.webp) | 17 | 75,5 % | Dois pirilampos nos ombros e uma chave inglesa gigante presa nas costas. |
| 18 | [SALVO BLINDADO](elenco/18-salvo-blindado.webp) | 12 | 91,6 % | O lenço branco passa sob a viseira de visão noturna. A blindagem é cor de areia. |
| 19 | [BIGORNA DE FORJA](elenco/19-bigorna-de-forja.webp) | 15 | 92,3 % | Duas chaminés com aros de brasa ficam atrás do pirilampo. O «03» mantém-se. |
| 20 | [BROTO SELVAGEM](elenco/20-broto-selvagem.webp) | 14 | 91,7 % | O «05» fica na frente do vaso. Duas filas de folhas ladeiam a cabeça. |
| 21 | [GANCHO NEGRO](elenco/21-gancho-negro.webp) | 20 | 82,5 % | Bicórnio, olho único vermelho, perna de pau e papagaio mecânico ao ombro. |
| 22 | [ÓRBITA DOURADA](elenco/22-orbita-dourada.webp) | 13 | 91,6 % | O aro dourado prende-se à mochila. A placa do peito tem três pontos. |
| 23 | [FAÍSCA TEMPESTADE](elenco/23-faisca-tempestade.webp) | 18 | 111,4 % | O «07» marca o peito. A coroa de raios fica entre dois grandes para-raios. |
| 24 | [BATIDA NEON](elenco/24-batida-neon.webp) | 19 | 93,5 % | Cruz acesa na touca, visor ciano e suporte de soro acima da mochila violeta. |
| 25 | [ECLIPSE RUBRO](elenco/25-eclipse-rubro.webp) | 16 | 100,5 % | A coroa de espigões ergue-se sobre o elmo carmesim. O disco negro fica nas costas. |
| 26 | [HÉLIO POENTE](elenco/26-helio-poente.webp) | 21 | 102,4 % | A auréola partida enquadra a crista. Um sol inteiro cobre o dorso das asas. |

### Os seis fillers

Oficinas do Circuito e Porto de Voltara

| Ficha | Robô | ID | Altura face ao BIT | Identificação |
| ---: | --- | ---: | ---: | --- |
| 27 | [NOVILÚNIO](elenco/27-novilunio.webp) | 24 | 105,2 % | Cornos segmentados, ombreiras com espigões e três garras em cada mão. |
| 28 | [PENUMBRA](elenco/28-penumbra.webp) | 25 | 101,7 % | Os cornos curvos ladeiam o elmo. O disco de pontas fica atrás da cabeça. |
| 29 | [UMBRA](elenco/29-umbra.webp) | 26 | 101,7 % | O disco de contorno rosa eleva-se acima do elmo. O emblema repete-se no peito. |
| 30 | [CORONA NEGRA](elenco/30-corona-negra.webp) | 27 | 80,8 % | Um aro solar dourado enquadra a fenda dos olhos no casco negro em forma de gota. |
| 31 | [NADIR](elenco/31-nadir.webp) | 28 | 81,4 % | O «10» assenta na chapa frontal. A pega e os ombros quadrados nivelam o casco. |
| 32 | [OCASO](elenco/32-ocaso.webp) | 29 | 89,3 % | A máscara tem duas ranhuras verticais. O peito exibe o eclipse de raios curtos. |
| 33 | [GRUMETE](elenco/33-grumete.webp) | 30 | 86,6 % | O aro preto passa à frente da vigia. Cada pinça termina em duas garras douradas. |
| 34 | [VIGIA](elenco/34-vigia.webp) | 31 | 86,8 % | A luneta fica à direita do olho único. O pescoço comprido separa o elmo do peito. |
| 35 | [ESCAFANDRO](elenco/35-escafandro.webp) | 32 | 72,4 % | A cúpula dourada encaixa no casco azul. A vigia assenta diretamente no tronco. |

### Mercado e Observatório

Os Desafinados e Os Satélites Perdidos

| Ficha | Robô | ID | Altura face ao BIT | Identificação |
| ---: | --- | ---: | ---: | --- |
| 36 | [COMPASSO](elenco/36-compasso.webp) | 33 | 87,5 % | Crista verde-menta, auscultadores quadrados e barras rosa no peito. |
| 37 | [REFRÃO](elenco/37-refrao.webp) | 34 | 92,4 % | O aro com orelhas une os auscultadores. As colunas redondas assentam nos ombros. |
| 38 | [GRAVE](elenco/38-grave.webp) | 35 | 81,7 % | O visor circular integra o casco roxo. Duas colunas ladeiam o microfone. |
| 39 | [AGUDO](elenco/39-agudo.webp) | 36 | 84,4 % | Dois altifalantes ficam acima dos olhos. Molas roxas unem o tronco e as pernas. |
| 40 | [BATUQUE](elenco/40-batuque.webp) | 37 | 95,5 % | A placa amarela tem um losango aberto. Os rodízios ficam sob os dois pés. |
| 41 | [ESTRONDO](elenco/41-estrondo.webp) | 38 | 90,1 % | O losango preto e amarelo fica junto à antena lateral. Os punhos têm aros rosa. |
| 42 | [REMIX](elenco/42-remix.webp) | 39 | 91,8 % | Uma pega coral une os auscultadores. O altifalante fica no centro do peito azul. |
| 43 | [COMETA](elenco/43-cometa.webp) | 40 | 91,7 % | O anel passa oblíquo em frente à cabeça. Dois propulsores substituem os pés. |
| 44 | [APOGEU](elenco/44-apogeu.webp) | 41 | 87 % | A parabólica dourada fica de lado. Dois leques de painéis sobem atrás dos ombros. |
| 45 | [PERIGEU](elenco/45-perigeu.webp) | 42 | 70,8 % | A lente cilíndrica sai do casco vermelho. Três lâminas abrem de cada lado. |
| 46 | [NEBULOSA](elenco/46-nebulosa.webp) | 43 | 74,3 % | Uma antena de ponta rosa coroa a esfera roxa. O aro marca a cintura. |
| 47 | [ASTEROIDE](elenco/47-asteroide.webp) | 44 | 89,7 % | Caixa marfim, botão laranja no topo e antebraços retangulares da mesma cor. |
| 48 | [ECLÍPTICA](elenco/48-ecliptica.webp) | 45 | 88,9 % | A luneta fica à direita do visor. Os antebraços verde-petróleo têm avisos amarelos. |
| 49 | [SATÉLITE](elenco/49-satelite.webp) | 46 | 93,4 % | O ponto laranja da antena repete a luz do painel entre os dois indicadores escuros. |

### Da Central ao Ferro-Velho

Central Elétrica, Bairro Alto e Ferro-Velho

| Ficha | Robô | ID | Altura face ao BIT | Identificação |
| ---: | --- | ---: | ---: | --- |
| 50 | [CENTELHA](elenco/50-centelha.webp) | 47 | 95,1 % | Duas hastes em ziguezague, visor de traço único e uma bobina amarela nas costas. |
| 51 | [RELÂMPAGO](elenco/51-relampago.webp) | 48 | 95,3 % | O visor atravessa a cabeça esférica. A bobina sobe junto ao pescoço. |
| 52 | [CHISPA](elenco/52-chispa.webp) | 49 | 89,5 % | Aros amarelos envolvem a torre violeta. Dois elétrodos curvam-se no topo. |
| 53 | [TROVÃO](elenco/53-trovao.webp) | 50 | 93,9 % | O raio laranja prolonga a faixa vertical do casco oval. Os pés terminam em garras. |
| 54 | [CURTO-CIRCUITO](elenco/54-curto-circuito.webp) | 51 | 97,3 % | O «07» fica junto ao raio branco. Uma mola amarela une a cintura e o peito. |
| 55 | [DÍZIMO](elenco/55-dizimo.webp) | 52 | 86,8 % | Um aro de ouro envolve a crista. A capa e as luvas acompanham o vermelho do casco. |
| 56 | [MURALHA](elenco/56-muralha.webp) | 53 | 86,6 % | Três placas sobrepostas em cada ombro e um medalhão de estrela sobre o peito. |
| 57 | [TITÃ](elenco/57-tita.webp) | 54 | 87,1 % | Uma estrela no topo da cabeça e outra no peito. A viseira cobre a largura do elmo. |
| 58 | [COLOSSO](elenco/58-colosso.webp) | 55 | 76,2 % | Coroa de três pontas acesas, casco largo de cobre e capa castanha. |
| 59 | [SINETE](elenco/59-sinete.webp) | 56 | 89,2 % | A placa marfim tem um único traço. A antena é fina e os braços chegam aos joelhos. |
| 60 | [OBUS](elenco/60-obus.webp) | 57 | 83,2 % | Pega no topo, três luzes em cada ombro e lagartas sob a blindagem de areia. |
| 61 | [MORTEIRO](elenco/61-morteiro.webp) | 58 | 88,1 % | A placa «02» fica sob o casulo de quatro tubos. Os olhos são duas barras amarelas. |
| 62 | [RAJADA](elenco/62-rajada.webp) | 59 | 78,4 % | Um losango luminoso ocupa a placa laranja. O «02» identifica o peito-tambor. |

### Das Docas à Avenida

Docas, Praça do Sol, Estufa, Forja e Avenida de Voltara

| Ficha | Robô | ID | Altura face ao BIT | Identificação |
| ---: | --- | ---: | ---: | --- |
| 63 | [PORCA](elenco/63-porca.webp) | 60 | 84,4 % | Óculos levantados sobre a caixa escura, punhos laranja e triângulo no peito. |
| 64 | [ANILHA](elenco/64-anilha.webp) | 61 | 84 % | O «06» fica ao lado da grelha. Uma lupa desce dos óculos sobre o visor. |
| 65 | [PARAFUSO](elenco/65-parafuso.webp) | 62 | 75,5 % | Os óculos dourados assentam no casco verde-petróleo. A grelha fica junto ao «06». |
| 66 | [ALVORADA](elenco/66-alvorada.webp) | 63 | 91,1 % | O aro com raios fica atrás da crista. A capa vermelha cai das ombreiras aladas. |
| 67 | [ZÉNITE](elenco/67-zenite.webp) | 64 | 88,9 % | O sol sobre a faixa escura marca o peito oval. A cabeça liga-se por um pescoço fino. |
| 68 | [AURÉOLA](elenco/68-aureola.webp) | 65 | 83,1 % | Uma esfera luminosa assenta sobre o elmo. Os suportes dourados ladeiam o visor. |
| 69 | [SEMENTE](elenco/69-semente.webp) | 66 | 99,5 % | As folhas roxas ladeiam o rebento. Um vaso pequeno prende-se ao dorso esférico. |
| 70 | [RAIZ](elenco/70-raiz.webp) | 67 | 77,5 % | Três folhas e uma haste coroam o casco em vaso. A aba verde cobre o visor. |
| 71 | [MALHO](elenco/71-malho.webp) | 68 | 85 % | Um pirilampo protegido por uma grelha e dois depósitos atrás da caixa cinzenta. |
| 72 | [TENAZ](elenco/72-tenaz.webp) | 69 | 84,5 % | A cúpula de aço tem uma faixa de perigo. O «03» fica junto da grelha do peito. |
| 73 | [RASTO](elenco/73-rasto.webp) | 70 | 95,3 % | A carcaça branca tem cantos vermelhos e olhos azuis. A placa dorsal tem uma luz. |
| 74 | [ATALHO](elenco/74-atalho.webp) | 71 | 90,5 % | O «01» fica ao lado do núcleo. A lente lateral e a faixa marfim distinguem o casco. |
| 75 | [BIT velho](elenco/75-bit-velho.webp) | 0 · bit2_* | Comparação visual com 01 | Aprovado. Só entra em cena a pedido. A ficha 01 continua a ser a referência da BD. |

## Pontos para revisão

- O nome da arma segue o catálogo. A forma segue as peças visíveis no cartão. A designação de família pode divergir da peça, sobretudo nas Oficinas, no Mercado, nas Docas e na Praça do Sol. O COMPASSO, por exemplo, tem um emissor de som e herda a designação «Seringa de Choque». O MAGNUS usa o «10» e as cores cinzenta e vermelha do modelo 11. É preciso confirmar a referência à bazuca no guião.
- A terceira expressão indica a zanga na corrupção do MAGNUS 11 e das variantes 12 a 21. As cores no rodapé são as referências de base do jogo. Fica por aprovar a representação da corrupção e da recuperação da cor em cena.
- Rever a contagem dos dedos nos pormenores das mãos, em especial da ÓRBITA DOURADA e do RAJADA. Conferir os satélites da ÓRBITA DOURADA, os raios do ECLIPSE RUBRO, a chave do ROSCA TURBO e a caixa lateral da ANILHA. Verificar a leitura da tristeza no RELÂMPAGO e na CHISPA e as divisões do visor do PARAFUSO.

## Fichas para rever

![Ficha do BIT com a mota voadora](bit.png)

![Ficha do AGENTE](agente.png)

![Ficha da BATIDA](batida.png)
