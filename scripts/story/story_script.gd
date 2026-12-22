extends RefCounted
## The story of the Modo história. NORMAL is the first Taça: BIT, an engineering student who
## spent his tuition on a speeding fine, enters the Taça Charge Arena to win the prize, and
## finds out that ECLIPSE is sabotaging the tournament. DIFÍCIL is the second season.
##
## Each boss has lines before the match and after it (won or lost); the speaker is a skin
## index, AGENTE (the traffic officer), LOCUTOR (VOLTZ, the tournament's announcer), NARRADOR
## (a caption with no portrait) or SCENE (a chapter card that changes the backdrop). Some
## "won" lines end in an interlude: a scene away from the arena that moves the plot on.

const NARRADOR = -1
const AGENTE = -2
const BIT = 0
const SALVO = 1
const ORBITA = 2
const BROTO = 3
const BIGORNA = 4
const ECLIPSE = 5
const ROSCA = 6
const FAISCA = 7
const BATIDA = 8
const GANCHO = 9
const HELIO = 10
const MAGNUS = 11
const BIT_ELITE = 22

# The opponents in the order the tournament puts them in front of BIT.
const ORDER = [ROSCA, SALVO, BIGORNA, BATIDA, BROTO, GANCHO, ORBITA, FAISCA, MAGNUS, HELIO, ECLIPSE]
# HÉLIO's match moves the story on whatever the result: he wins it easily with his ultimate,
# then teaches BIT the RAIO DE ELITE. From there BIT wears BIT DE ELITE.
const TEACHER = HELIO
const FINAL = ECLIPSE

# Scene cards: [SCENE, title, {"bg": backdrop, "chapter": small label, "place": where and when}].
# A line may carry options as a third element: {"mood": "hit"} (dazed face), {"phone": true}
# (heard over the phone), {"fx": "siren" / "shake"}, {"shadow": true} (a figure still in the
# dark: a black silhouette named "???").
const SCENE = -3
# The fight card shown right before a match: [VERSUS, "", {"left", "right", "round", "place", ...}].
const VERSUS = -5
const PAGE = -6
const LOCUTOR = -4
const SHADOW = {"shadow": true}

# The prologue and chapters 1 to 3: the deal in the dark, the fine, the phone call and the way
# to the training arena. The training match with BATIDA (the game's tutorial) comes right after.
const INTRO = [
	[SCENE, "NAS SOMBRAS", {"bg": "arena_5", "chapter": "PRÓLOGO", "place": "Posto Eclipse · uma semana antes da Taça"}],
	[NARRADOR, "Uma semana antes da Taça. Num posto abandonado nos arredores de Voltara, há uma única luz acesa."],
	[ECLIPSE, "As inscrições fecham na sexta-feira. Quero a lista de todos os pilotos antes disso.", SHADOW],
	[MAGNUS, "O dirigente aceitou os créditos. A lista chega amanhã.", SHADOW],
	[ECLIPSE, "Quem entra, quem treina, onde guarda as peças. Quero saber tudo.", SHADOW],
	[MAGNUS, "E os pilotos que não aceitarem perder?", SHADOW],
	[ECLIPSE, "Todos perdem. Uns na arena… outros antes de lá chegarem.", SHADOW],
	[NARRADOR, "Do outro lado da cidade, alguém não fazia ideia do que estava para vir. E ia chegar atrasado."],
	[SCENE, "A MULTA", {"bg": "rua", "chapter": "CAPÍTULO 1", "place": "Avenida de Voltara · 19:42"}],
	[NARRADOR, "Voltara, a cidade dos robôs. Fim de tarde, hora de ponta."],
	[NARRADOR, "O BIT estuda engenharia na Universidade de Voltara. Tem um projeto para entregar às oito. São sete e quarenta."],
	[PAGE, "", {"panels": ["n0_1", "n0_2"], "captions": ["Faltam vinte minutos.", "E um sinal vermelho."]}],
	[BIT, "Doze minutos de avenida. Oito, se apanhar os verdes. Só um bocadinho mais depressa…"],
	[NARRADOR, "UIII-UUU! UIII-UUU!", {"fx": "siren"}],
	[AGENTE, "Robô modelo BIT, encoste à direita e desligue os propulsores.", {"fx": "siren"}],
	[BIT, "Senhor agente, eu sei que ia rápido. Tenho uma entrega às oito e…"],
	[AGENTE, "Noventa e dois quilómetros por hora numa zona de cinquenta. São oitocentos créditos, a pagar já."],
	[BIT, "Oitocentos? Isso… é exatamente o que tenho para as propinas.", {"mood": "hit", "fx": "shake"}],
	[AGENTE, "Lamento, rapaz. A lei não sabe de propinas. Conduza com cuidado."],
	[NARRADOR, "O BIT pagou. Chegou à universidade às oito e cinco: sem projeto entregue e sem dinheiro para o semestre."],
	[SCENE, "UMA CHAMADA", {"bg": "quarto", "chapter": "CAPÍTULO 2", "place": "Casa do BIT · 21:15"}],
	[BIT, "Prazo das propinas: dia trinta. Saldo: zero. Plano: nenhum."],
	[BIT, "Se não pagar, perco o curso. Três anos de engenharia… para nada."],
	[BIT, "Há uma pessoa que resolve sempre tudo. Vou ligar à BATIDA."],
	[BATIDA, "BIT? São nove da noite. Partiste alguma coisa?", {"phone": true}],
	[BIT, "Só a carteira. Fui multado e paguei com o dinheiro das propinas."],
	[BATIDA, "Ai, BIT… Espera. Tens o noticiário ligado?", {"phone": true}],
	[BATIDA, "Abriram as inscrições da TAÇA CHARGE ARENA. O prémio deste ano paga o curso inteiro. E sobra.", {"phone": true}],
	[BIT, "A Taça? Eu sou um robô de série, BATIDA. Não tenho blindagem nem ultimate. Tenho um canhão de fábrica e um portátil."],
	[BATIDA, "Tens cabeça. Trabalho na enfermaria do circuito: já vi campeões a perder por pura teimosia.", {"phone": true}],
	[BATIDA, "E cada tijolo que partes na arena vale créditos. Trocas-os por habilidades na LOJA DE PODERES e vais crescendo.", {"phone": true}],
	[BIT, "E se eu fizer figura de parvo à frente do estádio inteiro?"],
	[BATIDA, "Então fazes figura de parvo com as propinas pagas. Amanhã, às nove, no Circuito Aurora. Eu treino contigo.", {"phone": true}],
	[BIT, "…Está bem. Às nove."],
	[SCENE, "O TREINO", {"bg": "treino", "chapter": "CAPÍTULO 3", "place": "Circuito Aurora · 09:00 do dia seguinte"}],
	[BATIDA, "Chegaste a horas. Isso já é uma vitória, BIT."],
	[BIT, "Não comeces."],
	[BATIDA, "Este é o Circuito Aurora, onde os pilotos treinam. As regras são simples: parte a minha muralha e mete a bola na minha baliza."],
	[BATIDA, "Quem marcar dois golos ganha. Hoje vou com calma: é só para aprenderes."],
	[BIT, "Muralha, bola, baliza, dois golos. Certo. Vamos a isso."],
]

# After the training match, whatever the result.
const TRAINING_WON = [
	[BATIDA, "Ganhaste-me à primeira. Sabes há quanto tempo eu jogo nesta arena?", {"mood": "hit"}],
	[BIT, "Calculei os ressaltos. É só geometria."],
	[BATIDA, "É só geometria, diz ele. Tens jeito, BIT. Muito jeito."],
]
const TRAINING_LOST = [
	[BATIDA, "Nada mal para a primeira vez. Leste os ressaltos melhor do que muitos profissionais."],
	[BIT, "Perdi."],
	[BATIDA, "Perdeste contra mim, e isso não conta. Tens jeito, BIT."],
]
const TRAINING_AFTER = [
	[BATIDA, "Está decidido: inscrevo-te hoje. A cerimónia de abertura é amanhã à noite."],
	[BIT, "Amanhã? …Está bem. Pelas propinas."],
	[BATIDA, "Pelas propinas. E porque mereces uma oportunidade."],
]

# Chapter 4: the opening ceremony. VOLTZ, the tournament's announcer, calls BIT's first fight.
const OPENING = [
	[SCENE, "A TAÇA", {"bg": "estadio", "chapter": "CAPÍTULO 4", "place": "Estádio de Voltara · Cerimónia de abertura"}],
	[NARRADOR, "Na noite seguinte, o Estádio de Voltara enche. Cem mil lugares, e nem um vazio."],
	[LOCUTOR, "SENHORAS E SENHORES, ROBÔS DE TODAS AS IDADES… BEM-VINDOS À TAÇA CHARGE ARENA!", {"fx": "shake"}],
	[LOCUTOR, "Eu sou o VOLTZ, a vossa voz na arena. Este ano há arenas novas, poderes novos e o maior prémio de sempre."],
	[LOCUTOR, "As regras não mudam: parte a muralha do adversário e mete-lhe a bola na baliza. Dois golos e passas à ronda seguinte."],
	[LOCUTOR, "Os tijolos que partires são teus. Entre combates, troca-os por habilidades na LOJA DE PODERES."],
	[LOCUTOR, "E na tribuna de honra, o campeão em título. O cavaleiro do sol… o HÉLIO!"],
	[HELIO, "Boa sorte a todos. Que vença quem lutar com honra."],
	[NARRADOR, "Na outra ponta da tribuna, um vulto escuro não aplaude."],
	[ECLIPSE, "Honra. Uma palavra bonita para quem nunca teve de lutar por nada.", SHADOW],
	[LOCUTOR, "Hoje há combates em todas as arenas da cidade. E há um estreante de quem toda a gente já fala…"],
	[BIT, "Um estreante de quem toda a gente fala? …Ai. Sou eu."],
	[LOCUTOR, "Na Oficina do Relógio: o mecânico mais rápido do circuito, ROSCA… contra o estudante de engenharia, BIT! QUE COMECE O COMBATE!", {"fx": "shake"}],
]

# The old one-scene prologue, kept for the recap's first lines of older saves.
const PROLOGUE = INTRO

const LINES = {
	ROSCA: {
		"before": [
			[PAGE, "", {"panels": ["n6_1", "n6_2"], "captions": ["Um estreante na grelha.", "O motor já ruge."]}],
			[ROSCA, "Então tu é que és o estudante? Um BIT de série na Taça. Isto vai ser rápido."],
			[BIT, "E tu és o ROSCA. A volta mais rápida do circuito no ano passado. Li sobre ti."],
			[ROSCA, "Leste? Então sabes que as minhas sentinelas disparam sozinhas. Vruum!"],
		],
		"won": [
			[ROSCA, "Partiste-me a muralha com um canhão de série… Estudaste mesmo, hein?"],
			[BIT, "As tuas sentinelas viram-se para o último tiro. É só nunca lhes dar esse lado."],
			[ROSCA, "Três temporadas e ninguém tinha reparado nisso. Tens futuro, miúdo."],
			[ROSCA, "Dica de mecânico: o próximo é o SALVO. Quatro mísseis que caem ao acaso. Nunca fiques parado no mesmo sítio."],
			[BATIDA, "Primeira vitória! Já tens tijolos, BIT. Passa pela LOJA DE PODERES antes da próxima ronda."],
		],
		"lost": [
			[ROSCA, "Vruum. Volta quando tiveres mais do que um canhão de série."],
			[BATIDA, "Respira. Gasta os tijolos na LOJA DE PODERES: uma boa habilidade muda tudo."],
		],
	},
	SALVO: {
		"before": [
			[SALVO, "Artilheiro SALVO, terceira divisão de assalto. Quatro mísseis prontos, recruta."],
			[BIT, "O ROSCA disse para nunca ficar parado. Anotado."],
			[SALVO, "O ROSCA fala demais. Mas desta vez tem razão. Em posição."],
		],
		"won": [
			[SALVO, "Manobras limpas. Não desperdiçaste um único tiro."],
			[SALVO, "Servi vinte anos. Sei reconhecer um soldado quando o vejo, mesmo com mochila de estudante."],
			[SALVO, "Próximo alvo: a BIGORNA. Muralha de aço e uma ultimate que a blinda. Guarda os golpes fortes para quando a blindagem cair."],
		],
		"lost": [
			[SALVO, "Negativo, recruta. Mexe-te mais e aprende na loja algo que parta muralhas depressa."],
		],
	},
	BIGORNA: {
		"before": [
			[BIGORNA, "Na minha forja, as muralhas são de aço. E tu és de lata."],
			[BIT, "Lata leve. Corre mais depressa."],
			[BIGORNA, "Hmpf. Vamos ver se também se dobra mais depressa."],
		],
		"won": [
			[BIGORNA, "Martelaste bem, lata. Levas o meu respeito."],
			[BIGORNA, "E uma notícia de que não vais gostar. Já vi a lista da próxima ronda."],
			[BIT, "Quem é?"],
			[BIGORNA, "Vais saber esta noite. Dorme, se conseguires."],
			# Interlude: the workshop at night.
			[SCENE, "A OFICINA", {"bg": "quarto", "chapter": "INTERLÚDIO", "place": "Casa do BIT · 23:40"}],
			[NARRADOR, "Nessa noite, o BIT não dorme. O braço do canhão está aberto em cima da bancada."],
			[BIT, "Três vitórias, três reparações. A este ritmo, gasto o prémio em parafusos antes de o ganhar."],
			[BIT, "Talvez eu seja só um estudante a brincar aos pilotos. Um robô de série no sítio errado."],
			[BIT, "Vou ligar à BATIDA. Ela sabe sempre o que dizer."],
			[NARRADOR, "« O número para que ligou não está disponível. »"],
			[NARRADOR, "Na rádio, o boletim da noite: « Ronda quatro: o estudante BIT contra a médica do circuito… a BATIDA! »"],
			[BIT, "A BATIDA? Ela inscreveu-se… e não me disse nada.", {"mood": "hit", "fx": "shake"}],
		],
		"lost": [
			[BIGORNA, "Volta quando a tua muralha for de aço. Ou aprende uma habilidade que a repare sozinha."],
		],
	},
	BATIDA: {
		"before": [
			[PAGE, "", {"panels": ["n8_1", "n8_2"], "captions": ["O silêncio da BATIDA.", "Dois amigos, uma Taça."]}],
			[BATIDA, "Desculpa não te ter atendido. Não sabia como te dizer."],
			[BIT, "Que também te inscreveste? Podias ter dito, BATIDA."],
			[BATIDA, "A enfermaria do circuito fecha no fim do ano. Sem o prémio, ninguém trata dos pilotos. Também tenho as minhas propinas."],
			[BIT, "Então não te vou facilitar."],
			[BATIDA, "Era o que eu queria ouvir. Luta a sério. No fim, eu trato-te das mazelas."],
		],
		"won": [
			[BATIDA, "É assim mesmo. Se tinha de perder, ainda bem que foi contigo."],
			[BIT, "E a enfermaria?"],
			[BATIDA, "Ganha a Taça e logo se vê. Ouve, BIT, agora a sério: chegam-me pilotos com avarias que não são de combate."],
			[BATIDA, "Fios cortados, chips que ninguém pôs lá. E todos tinham de enfrentar a equipa do ECLIPSE. Tem cuidado."],
			[BATIDA, "O próximo é o BROTO, o jardineiro. Parece fofinho, mas a ultimate dele faz crescer tijolos novos."],
		],
		"lost": [
			[BATIDA, "Nem a mim me passas, BIT? Vai à loja, treina e volta. Eu espero por ti."],
		],
	},
	BROTO: {
		"before": [
			[BROTO, "Olá, BIT. Trouxe-te um rebento de girassol. Dá sorte… ao adversário."],
			[BIT, "Obrigado… acho eu."],
			[BROTO, "Cuido das minhas muralhas como das plantas: com paciência. E elas crescem sempre."],
		],
		"won": [
			[BROTO, "Cortaste-me as flores todas. Mas com cuidado. Gosto disso."],
			[BROTO, "O GANCHO é o próximo. Um pirata com um gancho que puxa tudo. Não te deixes arrastar."],
			# Interlude: ECLIPSE and MAGNUS, out of the shadows.
			[SCENE, "ENTRETANTO", {"bg": "arena_5", "chapter": "INTERLÚDIO", "place": "Posto Eclipse · a mesma noite"}],
			[MAGNUS, "O estudante passou o BROTO, mestre. Cinco vitórias seguidas."],
			[ECLIPSE, "Um robô de série. Sem ultimate, sem patrocinador. E a multidão adora-o."],
			[MAGNUS, "Quer que trate dele na arena?"],
			[ECLIPSE, "Na arena, não. Na oficina. Põe um dos nossos chips no canhão dele. Que avarie à frente de toda a gente."],
			[MAGNUS, "Às suas ordens, mestre."],
		],
		"lost": [
			[BROTO, "As minhas flores voltam sempre a crescer. Tens de as partir mais depressa."],
		],
	},
	GANCHO: {
		"before": [
			[PAGE, "", {"panels": ["n9_1", "n9_2"], "captions": ["Cheira a sal.", "O capitão espera."]}],
			[GANCHO, "Arr! Um BIT perdido no meu recife. Que tesouro me trazes, marinheiro?"],
			[BIT, "Só dívidas, capitão."],
			[GANCHO, "Então lutas pelo ouro, como eu. Gosto de um adversário honesto."],
		],
		"won": [
			[GANCHO, "Levaste o saque, marinheiro. Justo."],
			[GANCHO, "Um conselho de pirata: há ratos no porão desta Taça. Vi gente do ECLIPSE a rondar as oficinas de noite."],
			[GANCHO, "E a próxima é a ÓRBITA. Vê tudo lá de cima e faz chover meteoros sobre metade do campo. Ataca pelos lados."],
		],
		"lost": [
			[GANCHO, "Ao mar contigo! Volta com melhores canhões."],
		],
	},
	ORBITA: {
		"before": [
			[ORBITA, "Calculei a tua trajetória, BIT. Probabilidade de vitória: três por cento."],
			[BIT, "Eu também faço contas. Esqueceste-te de uma variável."],
			[ORBITA, "Impossível. Qual?"],
			[BIT, "Eu."],
		],
		"won": [
			[ORBITA, "Erro de cálculo. Fascinante."],
			[ORBITA, "Os meus dados registam outra anomalia: os pilotos avariados perderam energia no mesmo segundo do combate. Não é acaso."],
			[ORBITA, "Próxima: a FAÍSCA, caçadora de tempestades. Os raios caem onde menos esperas. Protege a muralha."],
			# Interlude: the proof.
			[SCENE, "A PROVA", {"bg": "treino", "chapter": "INTERLÚDIO", "place": "Circuito Aurora · manhã seguinte"}],
			[NARRADOR, "Na manhã seguinte, no treino, o canhão do BIT engasga-se. Uma vez. Duas. À terceira, apaga-se."],
			[BIT, "Ontem estava perfeito. Calibrei-o eu."],
			[BATIDA, "Deixa-me ver. Abre o braço."],
			[BATIDA, "BIT… isto não é teu. Um chip colado ao cabo de energia. Desliga o canhão a meio do combate."],
			[BIT, "Tem uma marca gravada. Um círculo negro com um aro de luz."],
			[BATIDA, "Um eclipse. É igual aos chips que tirei a três pilotos na enfermaria."],
			[BIT, "Então é verdade. O ECLIPSE anda a sabotar a Taça. E agora quer sabotar-me a mim."],
			[BATIDA, "Se o acusares sem mais provas, ele diz que o chip é teu. E o expulso és tu."],
			[BIT, "Então guardo o chip e continuo a ganhar. Quanto mais longe eu for, mais perto ele vai ter de chegar."],
		],
		"lost": [
			[ORBITA, "Como previsto. Recalcula e volta."],
		],
	},
	FAISCA: {
		"before": [
			[FAISCA, "Sentes a eletricidade no ar, BIT? É a tempestade a chegar."],
			[BIT, "Sinto os meus circuitos todos a tremer."],
			[FAISCA, "Isso é bom sinal. Quer dizer que estás vivo!"],
		],
		"won": [
			[FAISCA, "Uau. Tens mais voltagem do que parece."],
			[FAISCA, "Ouve: o próximo é o MAGNUS, o braço armado do ECLIPSE. Anda a dizer a toda a gente que tem ordens para te tirar da Taça."],
			[BIT, "Que tente. Desta vez estou à espera dele."],
		],
		"lost": [
			[FAISCA, "Curto-circuito! Carrega as baterias e tenta outra vez."],
		],
	},
	MAGNUS: {
		"before": [
			[MAGNUS, "O mestre ECLIPSE mandou-me acabar com a tua pequena aventura, estudante."],
			[BIT, "Como acabaste com os pilotos que foram parar à enfermaria?"],
			[MAGNUS, "…Não sei do que falas. Bazuca pronta."],
		],
		"won": [
			[MAGNUS, "Impossível… um robô comum…"],
			[BIT, "Comum, mas com isto no bolso: um chip com o símbolo do teu mestre. Estava no meu canhão."],
			[MAGNUS, "Isso não prova nada. E o HÉLIO vai esmagar-te antes de chegares a quem quer que seja."],
			[BATIDA, "BIT, o HÉLIO é o campeão. A COROA SOLAR dele atravessa a arena inteira. Prepara-te."],
		],
		"lost": [
			[MAGNUS, "Como o mestre previu. Desiste, lata."],
		],
	},
	HELIO: {
		"before": [
			[PAGE, "", {"panels": ["n10_1", "n10_2"], "captions": ["O sol desce à arena.", "BIT ergue os olhos."]}],
			[HELIO, "Então és tu o BIT de quem todos falam. Mostra-me o que vales, pequeno."],
			[BIT, "Estou pronto, campeão."],
			[HELIO, "Ninguém está pronto para o sol."],
		],
		# Win or lose, HÉLIO teaches BIT the RAIO DE ELITE (see "teach").
		"lost": [
			[HELIO, "…Isto não foi justo. Tu não tens ultimate, e eu usei a minha contra ti."],
			[HELIO, "Mas vi como lutaste com tão pouco. Tens mais coração do que muitos campeões."],
		],
		"won": [
			[HELIO, "Venceste-me sem ultimate… Notável. Mas contra o ECLIPSE não vai chegar."],
		],
		"teach": [
			[BIT, "HÉLIO, antes de mais nada, olha para isto. Estava no meu canhão."],
			[HELIO, "Um chip do eclipse. Vi este desenho nos destroços de três pilotos. Nunca tive como o provar."],
			[HELIO, "Agora temos uma prova. Mas o ECLIPSE só cai se o venceres à frente de toda a cidade, na final."],
			[HELIO, "Por isso, vou ensinar-te o meu raio solar. Mais pequeno e mais fino do que o meu… mas é teu."],
			[HELIO, "O RAIO DE ELITE. Usa-o quando a escuridão dele abrir. É aí que a luz entra."],
			[NARRADOR, "O BIT ganhou a skin BIT DE ELITE, com a ultimate RAIO DE ELITE."],
			[BATIDA, "BIT… estás a brilhar. Literalmente."],
			[BIT_ELITE, "Pela enfermaria, pelos pilotos que ele sabotou. E pelas propinas."],
		],
	},
	ECLIPSE: {
		"before": [
			[LOCUTOR, "A GRANDE FINAL! De um lado, o estudante que ninguém esperava. Do outro, o invicto ECLIPSE!", {"fx": "shake"}],
			[PAGE, "", {"panels": ["n5_1", "n5_2"], "captions": ["A última ronda.", "A sombra tem rosto."]}],
			[ECLIPSE, "Então o robô de série chegou à final. Com um brilho emprestado."],
			[BIT_ELITE, "E com o teu chip. Sabotaste pilotos e compraste dirigentes. Hoje acaba, ECLIPSE."],
			[ECLIPSE, "Provas não ganham finais, estudante. A minha singularidade engole tudo. Até a tua luz."],
		],
		"won": [
			[ECLIPSE, "Não… a minha singularidade… vencida por um estudante?"],
			[NARRADOR, "A singularidade do ECLIPSE estremece. Sem dono, começa a crescer e a puxar o estádio para dentro.", {"fx": "shake"}],
			[LOCUTOR, "Atenção, público! Afastem-se da arena! A singularidade está descontrolada!", {"fx": "siren"}],
			[HELIO, "Para trás, todos! Eu seguro-a!"],
			[NARRADOR, "O HÉLIO abre a coroa solar e engole a escuridão de uma vez. Por um instante, o sol dele fica negro. Depois, volta a brilhar."],
			[HELIO, "Está contida. Ninguém se magoou."],
			[SCENE, "O CAMPEÃO", {"bg": "estadio", "chapter": "EPÍLOGO", "place": "Estádio de Voltara · Entrega da Taça"}],
			[LOCUTOR, "O BIT DE ELITE VENCE A TAÇA CHARGE ARENA!", {"fx": "shake"}],
			[NARRADOR, "Com o chip e com os dados da ÓRBITA, o Conselho das Arenas expulsa o ECLIPSE e o MAGNUS da Liga."],
			[BATIDA, "CAMPEÃO! O prémio paga a universidade… e chega para a enfermaria não fechar?"],
			[PAGE, "", {"panels": ["n12_1", "n12_2"], "captions": ["A bancada vem abaixo.", "A enfermaria fica aberta."]}],
			[BIT_ELITE, "Chega para as duas coisas. Fica com a tua parte, BATIDA."],
			[HELIO, "Bem feito, BIT. A arena está limpa outra vez."],
			[BIT_ELITE, "E desta vez… vou conduzir devagar."],
			[SCENE, "MAIS TARDE", {"bg": "arena_10", "chapter": "EPÍLOGO", "place": "Torre do Sol · nessa noite"}],
			[NARRADOR, "Nessa noite, no alto da Torre do Sol, o HÉLIO está sozinho."],
			[HELIO, "Está contida. Eu consigo contê-la. Ninguém precisa de saber."],
			[NARRADOR, "No peito do campeão, por um instante, a luz pisca… negra.", {"fx": "shake"}],
			[NARRADOR, "FIM DA PRIMEIRA TEMPORADA. Obrigado por jogares! No DIFÍCIL, a história continua."],
		],
		"lost": [
			[ECLIPSE, "Luz emprestada apaga-se depressa. Volta quando quiseres perder outra vez."],
			[HELIO, "Não desistas, BIT. Usa o RAIO DE ELITE quando ele abrir a singularidade."],
		],
	},
}

# ==============================================================================
# DIFÍCIL - Temporada 2. Months later MAGNUS wrecks the city, dark and corrupted; BIT, the
# only arena pilot there, takes him on. Freed, MAGNUS IMPERADOR (HÉLIO's old right hand)
# becomes his ally. The other pilots have vanished and come back to the tournament as dark
# silhouettes; BIT beats them one by one, BATIDA the last surprise before ECLIPSE. The corruption
# spread from HÉLIO, who swallowed the singularity at the end of the first Taça to save the
# stadium; but ECLIPSE is behind it all, the anomaly in the mountains included: he let HÉLIO
# swallow it on purpose. Who he is or where he came from nobody knows. Beating HÉLIO in the final gives everyone
# their memory back. In DIFÍCIL the rivals fight in their hard skins: a line with
# {"face": "dark"} is a corrupted friend, shown in that hard skin (its portrait, name and
# colour) with a deeper voice. The twist: MAGNUS wrecks the city in his usual skin; only once
# BIT beats him does the armour fall and MAGNUS IMPERADOR, his true form, step out.
const MAGNUS_IMP = 23
const HELIO_POENTE = 21
const BATIDA_NEON = 19
const ORDER_HARD = [MAGNUS, ROSCA, SALVO, BIGORNA, BROTO, GANCHO, ORBITA, FAISCA, BATIDA, ECLIPSE, HELIO]
const FINAL_HARD = HELIO
# Where each season-two fight happens: the corrupted worlds (arena_theme.gd DARK_THEMES).
const S2_WORLD = {MAGNUS: "cidade_negra", ROSCA: "vale_corrompido", SALVO: "abismo_neon", BIGORNA: "vale_corrompido",
	BROTO: "aurora_sombria", GANCHO: "abismo_neon", ORBITA: "eclipse_orbital", FAISCA: "aurora_sombria",
	BATIDA: "cidade_negra", ECLIPSE: "eclipse_orbital", HELIO: "aurora_sombria"}
const DARK = {"face": "dark"}

const S2_INTRO = [
	[SCENE, "O REGRESSO", {"bg": "cidade", "chapter": "TEMPORADA 2 · CAPÍTULO 1", "place": "Centro de Voltara · meses depois"}],
	[NARRADOR, "Meses depois da Taça. O BIT pagou a universidade, a enfermaria do circuito reabriu… e Voltara parecia em paz."],
	[NARRADOR, "Parecia."],
	[NARRADOR, "BUUUM!", {"fx": "shake"}],
	[BIT_ELITE, "O que foi isto? Vem do centro da cidade."],
	[NARRADOR, "Hologramas a cair, carros virados, alarmes por todo o lado. E no meio do fumo, uma figura enorme, de olhos acesos.", {"fx": "siren"}],
	[MAGNUS, "SUCATA… TUDO SUCATA… A CIDADE TEM DE FICAR EM SILÊNCIO.", {"face": "dark", "fx": "shake"}],
	[PAGE, "", {"panels": ["h0_1", "h0_2"], "captions": ["O chão treme.", "Do fumo surge MAGNUS."]}],
	[BIT_ELITE, "O MAGNUS? Foi expulso da Liga… mas está diferente. A armadura, os olhos… está todo escuro."],
	[AGENTE, "Civis, afastem-se! Já chamámos os pilotos de arena!", {"fx": "siren"}],
	[AGENTE, "…Pelo menos tentámos. Nenhum atende o comunicador."],
	[BIT_ELITE, "Não há tempo para esperar. Sou o único piloto de arena aqui."],
	[BIT_ELITE, "MAGNUS! Aqui! Se queres uma luta, é comigo."],
	[MAGNUS, "O ESTUDANTE… A LUZ DISSE-ME QUE VIRIAS.", {"face": "dark"}],
]

const S2_AFTER_MAGNUS = [
	[MAGNUS, "Argh… a minha cabeça… que luz é esta…?", {"face": "dark", "mood": "hit"}],
	[NARRADOR, "Um a um, os cadeados rebentam. O disco negro cai-lhe do peito… e por baixo acende-se um sol.", {"fx": "shake"}],
	[NARRADOR, "A armadura do MAGNUS estala e cai aos pedaços. Por baixo, marfim e ouro: MAGNUS IMPERADOR, a sua forma verdadeira.", {"fx": "shake"}],
	[BIT_ELITE, "Espera… o MAGNUS que todos conhecíamos era só uma carapaça?"],
	[MAGNUS_IMP, "Onde… onde estou? Tu és o BIT? O campeão da Taça?"],
	[BIT_ELITE, "Estavas a destruir a cidade. O que te aconteceu?"],
	[MAGNUS_IMP, "Aquela carapaça nunca fui eu. Antes do ECLIPSE, eu era o braço direito do HÉLIO. Treinávamos ao nascer do sol."],
	[MAGNUS_IMP, "Um dia, o ECLIPSE prendeu-me naquela armadura e fez de mim o seu cão de guarda. Desde então, vivo aos pedaços."],
	[MAGNUS_IMP, "Nem sabia porque trazia este farrapo à cintura. É a bandeira da minha equipa."],
	[MAGNUS_IMP, "E desta noite não me lembro de nada. Só de uma luz. Quente demais."],
	[BIT_ELITE, "Senhor agente! Onde estão os outros pilotos de arena?"],
	[AGENTE, "Ninguém sabe. Desapareceram todos na mesma semana. E a segunda temporada da Taça começa dentro de dias."],
	[SCENE, "SEM SINAL", {"bg": "quarto", "chapter": "TEMPORADA 2 · CAPÍTULO 2", "place": "Casa do BIT · nessa noite"}],
	[BIT_ELITE, "Vou ligar à BATIDA. Ela sabe sempre o que fazer…"],
	[NARRADOR, "« O número para que ligou não está disponível. »  Sem sinal."],
	[BIT_ELITE, "E o HÉLIO? …Nada. Também sem sinal."],
	[MAGNUS_IMP, "O HÉLIO não desaparece assim. Algo está muito errado."],
	[MAGNUS_IMP, "Eu fico contigo, BIT. Devo-te a liberdade. Vamos descobrir o que se passa."],
	[SCENE, "A SEGUNDA TEMPORADA", {"bg": "estadio", "chapter": "TEMPORADA 2 · CAPÍTULO 3", "place": "Estádio de Voltara · dias depois"}],
	[LOCUTOR, "BEM-VINDOS À SEGUNDA TEMPORADA DA TAÇA CHARGE ARENA!", {"fx": "shake"}],
	[LOCUTOR, "Este ano temos… participantes misteriosos. Inscreveram-se sem nome nem equipa."],
	[NARRADOR, "Um a um, os participantes entram na arena: silhuetas escuras, com luzes a arder onde deviam estar os olhos.", {"fx": "lineup"}],
	[MAGNUS_IMP, "BIT… aquelas formas, eu conheço-as. São os teus amigos. Estão como eu estava: corrompidos."],
	[BIT_ELITE, "Então vou vencê-los um a um. E trazê-los de volta."],
]

const S2_LINES = {
	MAGNUS: {
		"lost": [
			[MAGNUS, "SUCATA. COMO TODOS OS OUTROS.", {"face": "dark"}],
			[AGENTE, "Recua, rapaz! Reagrupa e tenta outra vez. Ele ainda está aqui."],
		],
	},
	ROSCA: {
		"before": [
			[LOCUTOR, "Primeiro combate: o campeão da temporada passada, o BIT DE ELITE… contra a sombra do ROSCA!"],
			[PAGE, "", {"panels": ["h6_1", "h6_2"], "captions": ["O mesmo motor.", "Outro olhar."]}],
			[ROSCA, "Vruum… a tua sucata vai ser minha, estudante.", DARK],
			[BIT_ELITE, "ROSCA, sou eu, o BIT. Disseste que eu tinha futuro, lembras-te?"],
			[ROSCA, "Futuro… não há futuro. Só a luz.", DARK],
		],
		"won": [
			[ROSCA, "…BIT? Não… não me lembro de ti. Só de uma luz… quente demais.", {"face": "dark", "mood": "hit"}],
			[MAGNUS_IMP, "A mesma luz de que eu me lembro. Vamos continuar."],
		],
		"lost": [[ROSCA, "Vruum. Próximo.", DARK]],
	},
	SALVO: {
		"before": [
			[SALVO, "Alvo identificado. Ordens: eliminar.", DARK],
			[BIT_ELITE, "Ordens de quem, SALVO?"],
			[SALVO, "Da luz. A luz dá as ordens.", DARK],
		],
		"won": [
			[SALVO, "Ordens… de quem? Vinte anos de serviço e não sei de quem são as minhas ordens.", {"face": "dark", "mood": "hit"}],
		],
		"lost": [[SALVO, "Alvo neutralizado.", DARK]],
	},
	BIGORNA: {
		"before": [
			[BIGORNA, "A forja arde. E tu vais para o fogo.", DARK],
			[BIT_ELITE, "Chamaste-me lata. Continuo a ser. E continuo a dobrar sem partir."],
		],
		"won": [
			[BIGORNA, "A minha cabeça é um martelo a bater… deixa-me.", {"face": "dark", "mood": "hit"}],
			[MAGNUS_IMP, "Todos falam de fogo e de luz. Isto não é obra do ECLIPSE sozinho."],
			# Interlude: a memory of the first final.
			[SCENE, "MEMÓRIAS", {"bg": "quarto", "chapter": "TEMPORADA 2 · INTERLÚDIO", "place": "Casa do BIT · madrugada"}],
			[NARRADOR, "De madrugada, o MAGNUS IMPERADOR acorda num sobressalto."],
			[MAGNUS_IMP, "Lembrei-me de uma coisa. Da noite da final da primeira Taça."],
			[MAGNUS_IMP, "Eu ainda estava preso na carapaça, nas bancadas. Vi o HÉLIO engolir a singularidade para salvar o estádio."],
			[BIT_ELITE, "Eu também vi. Foi o que nos salvou a todos."],
			[MAGNUS_IMP, "Sim. Mas vi mais uma coisa. Quando a engoliu, os olhos dele ficaram negros. Só um segundo. E sorriu."],
			[BIT_ELITE, "O HÉLIO? Não pode ser. Deve ter sido o fumo, a confusão…"],
			[MAGNUS_IMP, "Talvez. Espero bem que sim."],
		],
		"lost": [[BIGORNA, "Derretido. Como tudo o resto.", DARK]],
	},
	BROTO: {
		"before": [
			[BROTO, "As minhas flores… ficaram negras. Tu também vais ficar.", DARK],
			[BIT_ELITE, "BROTO… até tu."],
		],
		"won": [
			[BROTO, "Porque é que me sinto tão triste…? Acho que tinha um girassol para ti.", {"face": "dark", "mood": "hit"}],
		],
		"lost": [[BROTO, "Murcha, pequena flor.", DARK]],
	},
	GANCHO: {
		"before": [
			[GANCHO, "Arr… o tesouro agora é do sol negro. E tu és a próxima presa.", DARK],
			[PAGE, "", {"panels": ["h9_1", "h9_2"], "captions": ["A maré virou.", "Um sol negro no horizonte."]}],
			[MAGNUS_IMP, "Sol negro… ouviste isto, BIT?"],
		],
		"won": [
			[GANCHO, "Perdi o rumo, marinheiro… não sei quem me deu este mapa.", {"face": "dark", "mood": "hit"}],
			[GANCHO, "Só me lembro de uma torre. Alta, dourada… e fria por dentro.", DARK],
		],
		"lost": [[GANCHO, "Ao fundo do mar contigo.", DARK]],
	},
	ORBITA: {
		"before": [
			[ORBITA, "Probabilidade de resistires à escuridão: zero.", DARK],
			[BIT_ELITE, "Já me deste três por cento uma vez. E falhaste."],
		],
		"won": [
			[ORBITA, "Erro… os meus dados foram… reescritos.", {"face": "dark", "mood": "hit"}],
			[BIT_ELITE, "Reescritos por quem, ÓRBITA?"],
			[ORBITA, "Por uma luz… no céu. A coordenada é a Torre do Sol.", DARK],
			# Interlude: the Sun Tower.
			[SCENE, "A TORRE DO SOL", {"bg": "arena_s2_10", "chapter": "TEMPORADA 2 · INTERLÚDIO", "place": "Torre do Sol · meia-noite"}],
			[NARRADOR, "A Torre do Sol, a casa do campeão. As portas estão abertas. As luzes, apagadas."],
			[MAGNUS_IMP, "Treinei aqui anos a fio. Nunca a vi às escuras."],
			[BIT_ELITE, "Está um registo aberto no terminal. É do HÉLIO."],
			[NARRADOR, "« Dia 1. A singularidade está contida. Eu consigo contê-la. Ninguém precisa de saber. »"],
			[NARRADOR, "« Dia 40. Ela fala comigo. Diz que a luz e a escuridão são a mesma coisa, vista de lados diferentes. »"],
			[NARRADOR, "« Dia 90. Já não preciso de a conter. Preciso de a partilhar. Começo pelos meus amigos. »"],
			[BIT_ELITE, "Não… foi ele. Foi o HÉLIO que corrompeu toda a gente."],
			[MAGNUS_IMP, "Não o HÉLIO que eu conheço. A coisa que ele engoliu para nos salvar."],
			[BIT_ELITE, "Então temos de chegar à final. E salvá-lo também a ele."],
		],
		"lost": [[ORBITA, "Como calculado.", DARK]],
	},
	FAISCA: {
		"before": [
			[FAISCA, "A tempestade agora é negra!", DARK],
			[BIT_ELITE, "Disseste-me que sentir os circuitos a tremer era sinal de estar vivo. Lembras-te?"],
		],
		"won": [
			[FAISCA, "Curto-circuito… na memória… mas acho que me lembro de ti.", {"face": "dark", "mood": "hit"}],
			[LOCUTOR, "E agora, senhoras e senhores… uma participante que ninguém esperava!"],
		],
		"lost": [[FAISCA, "Trovão. Fim.", DARK]],
	},
	BATIDA: {
		"before": [
			[BATIDA, "…", DARK],
			[BIT_ELITE, "BATIDA? Não… tu não.", {"mood": "hit", "fx": "shake"}],
			[PAGE, "", {"panels": ["h8_1", "h8_2"], "captions": ["BIT reconhece o ritmo.", "Ela já não o reconhece."]}],
			[BATIDA, "Não conheço nenhum BIT. Fica quieto… isto não vai doer nada.", DARK],
			[MAGNUS_IMP, "Ela não te reconhece, BIT. Vence-a: é a única maneira de a ajudar."],
		],
		"won": [
			[BATIDA, "BIT…? Esse nome soa-me a casa. Mas não sei porquê…", {"face": "dark", "mood": "hit"}],
			[BIT_ELITE, "Eu vou trazer-te de volta, BATIDA. Prometo."],
		],
		"lost": [[BATIDA, "Silêncio. Finalmente.", DARK]],
	},
	ECLIPSE: {
		"before": [
			[LOCUTOR, "MEIA-FINAL! O vilão da temporada passada está de volta: o ECLIPSE!"],
			[PAGE, "", {"panels": ["h5_1", "h5_2"], "captions": ["A sombra regressou.", "Quem a comanda agora?"]}],
			[BIT_ELITE, "ECLIPSE. Estás corrompido como os outros… ou foste tu outra vez?"],
			[ECLIPSE, "Corrompido, eu? Estudante… sou eu quem corrompe.", DARK],
		],
		"won": [
			[ECLIPSE, "Venceste… tarde demais. A semente já cresceu. Olhem para o sol.", {"face": "dark", "mood": "hit"}],
			[ECLIPSE, "Na final, deixei o HÉLIO engolir a minha singularidade. Ela precisava de uma casa. Escolhi a mais brilhante.", DARK],
			[BIT_ELITE, "A anomalia na montanha, o MAGNUS, os meus amigos… foste sempre tu. Quem és tu, afinal?"],
			[ECLIPSE, "Pergunta a quem se lembrar de mim. Ninguém? Foi a primeira memória que apaguei.", DARK],
			[NARRADOR, "O BIT venceu o ECLIPSE. Mas os amigos continuam sem memória. Só falta um combate."],
			[MAGNUS_IMP, "Chegou a hora, BIT. O HÉLIO."],
		],
		"lost": [[ECLIPSE, "A escuridão tem paciência.", DARK]],
	},
	HELIO: {
		"before": [
			[SCENE, "A FINAL", {"bg": "estadio", "chapter": "TEMPORADA 2 · FINAL", "place": "Estádio de Voltara · a grande final"}],
			[LOCUTOR, "A GRANDE FINAL! Do outro lado da arena… o finalista mistério!", {"fx": "shake"}],
			[HELIO, "Pequeno BIT. Ensinei-te o meu raio… agora vou apagá-lo.", DARK],
			[PAGE, "", {"panels": ["h10_1", "h10_2"], "captions": ["A voz do mestre.", "O brilho da singularidade."]}],
			[MAGNUS_IMP, "HÉLIO! Sou eu, o teu braço direito. Li o teu registo. Sei que tentaste contê-la."],
			[HELIO, "Contê-la? Ela mostrou-me a verdade. O sol negro vai engolir a Taça… e a memória de todos.", DARK],
			[BIT_ELITE, "Naquela noite, salvaste o estádio inteiro. Agora é a minha vez de te salvar a ti."],
		],
		"won": [
			[HELIO, "Esta luz… é a minha. A que te ensinei…", {"face": "dark", "mood": "hit"}],
			[NARRADOR, "O RAIO DE ELITE atravessa o sol negro. A singularidade desfaz-se em mil faíscas, e desta vez não sobra nada."],
			[NARRADOR, "Por todo o estádio, as silhuetas voltam a ganhar cor."],
			[SCENE, "A LUZ DE VOLTA", {"bg": "estadio", "chapter": "EPÍLOGO", "place": "Estádio de Voltara"}],
			[HELIO_POENTE, "BIT… o que é que eu fiz? Pensei que a conseguia controlar. Obrigado por me trazeres de volta."],
			[BIT_ELITE, "Seguraste-a para nos salvar. Só não tinhas de a segurar sozinho."],
			[PAGE, "", {"panels": ["h12_1", "h12_2"], "captions": ["A cor regressa.", "O mestre volta a sorrir."]}],
			[MAGNUS_IMP, "Bem-vindo de volta, mestre."],
			[BATIDA_NEON, "BIT! Lembro-me de tudo! Da multa, do treino… de ti!", {"fx": "shake"}],
			[BIT_ELITE, "Bem-vinda de volta, BATIDA."],
			[LOCUTOR, "O BIT DE ELITE É BICAMPEÃO DA TAÇA CHARGE ARENA!", {"fx": "shake"}],
			[NARRADOR, "FIM DA SEGUNDA TEMPORADA. Obrigado por jogares!"],
		],
		"lost": [
			[HELIO, "O sol nunca se põe para ti, pequeno.", DARK],
			[MAGNUS_IMP, "Levanta-te, BIT. Usa o RAIO DE ELITE: a luz dele também é tua."],
		],
	},
}

static func hard_lines(boss: int, moment: String) -> Array:
	var out: Array = []
	for line in S2_LINES.get(boss, {}).get(moment, []):
		var copy = Array(line).duplicate()
		if copy.size() > 2 and copy[2] is Dictionary:
			copy[2] = copy[2].duplicate()
		out.append(copy)
	return out

static func versus(left: int, right: int, step: int, total: int, place: String, rival_dark: bool = false) -> Array:
	# The fight card: BIT on the left, the rival on the right, the round and the arena.
	return [VERSUS, "", {"left": left, "right": right, "round": TranslationServer.translate("RONDA %d DE %d") % [step + 1, total] if step >= 0 else "TREINO",
		"place": place, "dark": rival_dark}]

static func voice_key(who: int) -> String:
	# Hard skins speak with their boss's voice (BIT DE ELITE has its own).
	if who >= 0 and who != BIT_ELITE:
		var base = preload("res://scripts/progression/skins.gd").base_of(who)
		if base >= 0:
			return str(base)
	return face_key(who)

static func lines(boss: int, moment: String) -> Array:
	var out: Array = []
	for line in LINES.get(boss, {}).get(moment, []):
		var copy = Array(line).duplicate()
		if copy.size() > 2 and copy[2] is Dictionary:
			copy[2] = copy[2].duplicate()
		out.append(copy)
	# Beaten, the rival says its first words dazed.
	if moment == "won" and not out.is_empty() and int(out[0][0]) == boss:
		if out[0].size() > 2 and out[0][2] is Dictionary:
			out[0][2]["mood"] = "hit"
		else:
			out[0].append({"mood": "hit"})
	return out

static func round_card(step: int, boss: int, arena_name: String, bg: String = "") -> Array:
	# The card that opens each round: the rival's name over its own arena.
	return [SCENE, speaker_name(boss), {"round_index": step, "bg": bg if bg != "" else "arena_%d" % boss, "chapter": TranslationServer.translate("RONDA %d DE %d") % [step + 1, ORDER.size()], "place": arena_name}]

static func face_key(who: int) -> String:
	match who:
		AGENTE: return "agente"
		LOCUTOR: return "locutor"
		NARRADOR, SCENE: return "narrador"
	return str(who)

static func speaker_name(who: int) -> String:
	match who:
		NARRADOR, SCENE: return ""
		AGENTE: return "AGENTE"
		LOCUTOR: return "VOLTZ"
	return String(preload("res://scripts/progression/skins.gd").CATALOG[who].name)

# Os identificadores e a ordem são persistentes. Nos pares muda o rival ao primeiro golo do BIT.
const FILLERS = [
	{"id":"e1", "band":"eclipse", "after":BROTO, "members":[24,25], "title":"Um segundo em falta",
	"intro":[[PAGE, "", {"panels": ["e1_1", "e1_2"], "captions": ["Um segundo roubado.", "Dois reflexos."]}],
		[BIT,"O relógio da oficina saltou um segundo. E a porta abriu sozinha."],
		[24,"Entrei de olhos apagados. Como me viste?"], [25,"Eu apaguei as câmaras. Esqueci-me do reflexo no vidro."]],
	"won":[[25,"Toma o segundo que faltava. Vês o fio cor-de-rosa?"], [BIT,"Vai até ao banco de ensaio."]],
	"lost":[[24,"Agora fecha os olhos. Vamos desaparecer outra vez."]]},
	{"id":"e2", "band":"eclipse", "after":BROTO, "members":[26,27], "title":"O fio cor-de-rosa",
	"intro":[[PAGE, "", {"panels": ["e2_1", "e2_2"], "captions": ["O fio entra na oficina.", "Alguém apaga a luz."]}],
		[26,"Cada nó marca uma máquina. Não desates esse."], [BIT,"É o número da minha bancada."],
		[27,"Se eu cortar a luz, nem o teu número vais ver."]],
	"won":[[27,"A corrente voltou. Há alguém preso debaixo da cúpula."], [BIT,"Então ajudem-me a levantá-la."]],
	"lost":[[26,"No escuro, o fio volta a ser meu."]]},
	{"id":"e3", "band":"eclipse", "after":BROTO, "members":[28,29], "title":"O último turno",
	"intro":[[PAGE, "", {"panels": ["e3_1", "e3_2"], "captions": ["A solda ainda está quente.", "A chave roda na porta."]}],
		[28,"Era para esconder a solda. O chefe trancou-me cá dentro."], [29,"E tu trouxeste uma testemunha."],
		[BIT,"Trouxe uma chave. Afasta-te da porta."]],
	"won":[[29,"Fui eu que cortei as peças. Não te vou dizer para quem."], [28,"Pela primeira vez, vou sair daqui antes de nascer o sol."]],
	"lost":[[29,"O turno só acaba quando eu mandar."]]},
	{"id":"g1", "band":"gancho", "after":GANCHO, "members":[30], "title":"Carga sem dono",
	"intro":[[PAGE, "", {"panels": ["g1_1", "g1_2"], "captions": ["Três pancadas no cais.", "Uma pausa. Mais três."]}],
		[BIT,"Há um cofre a bater debaixo do cais."], [30,"Eu só varro o convés. E os curiosos que sobem a bordo."]],
	"won":[[30,"Pergunta ao VIGIA. Ele riscou o número do cofre."], [BIT,"E deixou a tinta fresca no diário."]],
	"lost":[[30,"Homem ao mar! Outra vez."]]},
	{"id":"g2", "band":"gancho", "after":GANCHO, "members":[31], "title":"A linha rasurada",
	"intro":[[PAGE, "", {"panels": ["g2_1", "g2_2"], "captions": ["Do alto do mastro…", "…alguém viu tudo."]}],
		[31,"Vejo tudo deste mastro. Até o medo nas tuas mãos."], [BIT,"Então também viste quem atirou o cofre ao mar."]],
	"won":[[31,"Era uma armadilha. O mergulhador ainda está lá em baixo."], [BIT,"Dá-me a corda. Agora."]],
	"lost":[[31,"Da próxima vez, sobe com a maré."]]},
	{"id":"g3", "band":"gancho", "after":GANCHO, "members":[32], "title":"O coração do porto",
	"intro":[[PAGE, "", {"panels": ["g3_1", "g3_2"], "captions": ["A corda estica.", "Lá em baixo, um sinal."]}],
		[32,"O meu íman ficou preso ao cofre. Cada pancada puxa-me mais fundo."], [BIT,"Deixa-me inverter o campo. Confia em mim."]],
	"won":[[32,"Era o sino do velho farol. Ainda bate certo."], [BIT,"Devolve-o ao porto. Hoje já nos guiou a casa."]],
	"lost":[[32,"A corda está a ceder. Tenta outra vez."]]},
]

static func episode_lines(episode: Dictionary, moment: String) -> Array:
	var dock: bool = episode.band == "gancho"
	var card = [SCENE, episode.title, {"chapter":"FILLER", "place":"Porto de Voltara" if dock else "Oficinas do Circuito",
		"bg":"arena_9" if dock else "ferro_velho", "quiet":moment != "intro"}]
	if episode.has("rule"):
		card[2].chapter = DISTRICTS[episode.band][2]
		card[2].place = DISTRICTS[episode.band][1]
		if episode.band != "salvo":
			card[2].bg = "arena_%d" % episode.after
	return [card] + episode[moment]

# City contracts never go into the tournament or the season recap.
const DISTRICTS = {
	"batida":[ROSCA,"Mercado","OS DESAFINADOS","As bancas estão vazias. Quem pôs a música tão alta?"],
	"orbita":[SALVO,"Observatório","OS SATÉLITES PERDIDOS","Aquela estrela caiu duas vezes. Vamos ver a carga?"],
	"faisca":[BIGORNA,"Central Elétrica","OS LADRÕES DE CORRENTE","Há um bairro sem luz. Segue os cabos amarelos."],
	"magnus":[MAGNUS,"Bairro Alto","OS COBRADORES","As lojas pagam para abrir a porta. Quem recebe?"],
	"salvo":[BROTO,"Ferro-Velho","OS DESERTORES","Ouves os sinais por trás da sucata?"],
	"rosca":[GANCHO,"Docas","O DESMANCHE","A buzina do carro roubado ainda toca no cais."],
	"helio":[HELIO,"Praça do Sol","OS ALVORADAS","Os espelhos apontam todos ao mesmo sítio."],
	"broto":[BATIDA,"Estufa","OS ENXERTOS","A flor desaparecida deixou um rasto de pólen."],
	"bigorna":[BIGORNA,"Forja","OS MALHADORES","Ouvem-se marteladas na Forja a esta hora… vais espreitar?"],
	"bit":[ROSCA,"Avenida de Voltara","OS PROTÓTIPOS","Outra corrida ilegal na avenida da multa?"],
}
const CONDITIONS = ["Vence em %d s.", "Rival com %d tijolos blindados.", "Vence sem sofrer golos.", "O rival começa com %d de carga.", "Vence com menos %d tijolos.", "Vence sem usar poderes.", "O rival começa com %d s de espelho."]

static func city_episodes() -> Array:
	var result := []
	var counts := {}
	var skins = preload("res://scripts/progression/skins.gd").CATALOG
	for i in range(33, skins.size()):
		var band: String = skins[i].band
		var area: Array = DISTRICTS[band]
		var n: int = counts.get(band, 0)
		counts[band] = n + 1
		var rule = (DISTRICTS.keys().find(band) + n) % CONDITIONS.size()
		var value: int = [110 - n * 5, 6 + n, 0, 7 + n, 3 + n, 0, 8 + n][rule]
		var objective = String(TranslationServer.translate(CONDITIONS[rule]))
		if value > 0:
			objective = objective % value
		result.append({"id":"city%d" % i, "after":area[0], "title":skins[i].name, "members":[i],
			"band":band, "rule":rule, "value":value, "objective":objective,
			"intro":[[AGENTE,area[3]], [NARRADOR,skins[i].about], [BIT,CONDITIONS[rule],{"amount":value}]],
			"won":[[AGENTE,"Missão cumprida. O bairro está seguro."]],
			"lost":[[i,"Hoje não me apanhas."]]})
	return result
