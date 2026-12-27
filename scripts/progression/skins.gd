extends RefCounted
## Cosmetic pilot skins. Every skin but the first is a campaign boss: beating its level
## unlocks it. Progress stays on this device.
const CONFIG_PATH = "user://skins.cfg"
const SecurityGuard = preload("res://systems/security/SecurityGuard.gd")
const SHOT_SOUND = "res://audio/sfx/premium/shot_%d_0.wav"
# "level" is the campaign level (2-11) whose boss wears the skin; 0 means always owned.
# "ultimate" is the power in the third slot (see Powers.ULTIMATES); "" while one is missing.
# Level 1 is a training bout against a copy of the standard pilot, so it unlocks nothing.
# Empty colours fall back to the team colour, so each side stays readable.
# Each skin also restyles its team's bricks ("bricks" names that theme).
const CATALOG = [
	{"name": "BIT", "ultimate": "", "weapon": "Canhão de Braço", "bricks": "Monitores retro", "about": "Um robô de série que estuda engenharia e faz as contas aos ressaltos: «é só geometria». Cabeça-ecrã com sorriso, óculos da mota na testa, blusão da universidade, uma mochila-jato que ele próprio montou e ancas em transferidor. A mão recolhe, o antebraço abre-se em quatro chapas e o canhão de bobinas cresce lá de dentro.", "level": 0,
		"body": "", "light": "", "shot": ""},
	{"name": "SALVO", "ultimate": "volley", "weapon": "Metralhadora Pesada", "bricks": "Caixas de munição", "about": "Veterano da grande guerra robótica: velho, amolgado e remendado, mas ainda dá cartas; o casulo de mísseis abre no ombro e a metralhadora pesada sai da mão.", "level": 2,
		"body": "76824a", "light": "ffb35c", "shot": "ffb35c"},
	{"name": "ÓRBITA", "ultimate": "meteors", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "about": "Astrónoma calculista num fato espacial: quem o conduz é um robozinho de olhos-ecrã dentro do capacete. Um anel de planeta roda-lhe à cintura e a mão desdobra-se na luneta de plasma.", "level": 9,
		"body": "5b50c4", "light": "c6a8ff", "shot": "c6a8ff"},
	{"name": "BROTO", "ultimate": "bloom", "weapon": "Semeador", "bricks": "Jarros mecânicos", "about": "Jardineiro de estufa, simpático e bem-disposto: folhas como orelhas, um vaso de flores às costas e um semeador de sementes de luz.", "level": 6,
		"body": "78bd57", "light": "d8ff8a", "shot": "b8f070"},
	{"name": "BIGORNA", "ultimate": "plating", "weapon": "Perfuradora", "bricks": "Bigornas de forja", "about": "Forte e robusto, uma máquina de carregar e escavar pesos: cabeça-visor com pirilampo, faixas de perigo, lagartas nos pés e uma broca no braço que fura qualquer muralha.", "level": 3,
		"body": "f2b91c", "light": "ff9f2e", "shot": "ffb02e"},
	{"name": "ECLIPSE", "ultimate": "singularity", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "about": "O grande vilão: foi ele que abriu a anomalia e que corrompeu os outros pilotos. Traz a singularidade a pairar na garra, lâminas de obsidiana a flutuar atrás dos ombros e, entre os cornos, o sol do HÉLIO apagado. Ninguém sabe o seu passado: raspou o próprio número. Nunca sorri. O punho recolhe e as lascas do braço voam até formarem a Espada do Eclipse.", "level": 10,
		"body": "27272f", "light": "ff3b4d", "shot": "a873ff"},
	{"name": "ROSCA", "ultimate": "sentries", "weapon": "Minigun de Rebites", "bricks": "Caixas de engrenagens", "about": "Engenheiro da oficina, velho, rezingão e sabichão, mas boa pessoa: capacete de obra com lanterna, fato-macaco com faixas refletoras, cinto de ferramentas e chave inglesa na mão. Monta sentinelas de minigun em segundos.", "level": 5,
		"body": "2b5d8a", "light": "ffc21a", "shot": "ffc21a"},
	{"name": "FAÍSCA", "ultimate": "thunder", "weapon": "Catana do Trovão", "bricks": "Geradores de Tesla", "about": "Caçador de tempestades com hábitos de ninja, rápido como um relâmpago: capuz e máscara de aço, roupa de chapas, uma crista elétrica e seis tambores do trovão a flutuar atrás dele. A catana do trovão anda embainhada às costas: puxa-a por cima do ombro e corta o ar em C.", "level": 8,
		"body": "2f7de0", "light": "7ff4ff", "shot": "8aeeff"},
	{"name": "BATIDA", "ultimate": "surge", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "about": "Médica do circuito, atenciosa com toda a gente e amiga do BIT: bandelete com o espelho de médico, bata branca aberta por cima da cápsula de comprimido, estetoscópio, prancheta na mão e mochila com dois frascos acesos. Dispara com uma seringa gigante e a SOBRECARGA é uma dose de adrenalina.", "level": 4,
		"body": "e23a4e", "light": "4ff2c8", "shot": "4ff2c8"},
	{"name": "GANCHO", "ultimate": "plunder", "weapon": "Âncora de Guerra", "bricks": "Baús de pirata", "about": "Rapaz desajeitado que sonha ser capitão de um barco: gorro de lona, um só olho, casaca grande demais, camisola às riscas que não chega para a barriga, espada de pau e a roda do leme às costas. Só lhe falta o barco. A mão recolhe para dentro da manga, e de lá sai uma âncora de guerra.", "level": 7,
		"body": "c2472e", "light": "ffcf5a", "shot": "ffc84a"},
	{"name": "HÉLIO", "ultimate": "sun_ray", "weapon": "Espada Solar", "bricks": "Obeliscos solares", "about": "O cavaleiro do sol, campeão da Taça e líder da equipa Raio Solar, respeitado por todos: o mais alto dos pilotos, de marfim, ouro e azul, com louros no elmo, auréola a flutuar e asas de anjo que se abrem quando carrega a luz. Traz o escudo no braço e a lâmina deitada no antebraço, que se abre como uma tesoura e se fecha na Espada Solar.", "level": 11,
		"body": "f0b429", "light": "ffe36a", "shot": "ffdf5c"},
	{"name": "MAGNUS", "ultimate": "b_forge", "weapon": "Bazuca do Eclipse", "bricks": "Bastiões imperiais", "about": "O braço armado do ECLIPSE, o mais forte e robusto de todos: armadura preta fechada a cadeado, visor rachado e um eclipse cravado no peito. Não se lembra de quem era; só não larga o farrapo que traz à cintura. O braço engole o punho e faz-se bazuca.", "level": 0,
		"body": "27387c", "light": "ffd477", "shot": "ffd477"},
	# Modo difícil da história: o mesmo chefe, outra cor e alguns adereços. "hard_of" é o
	# chefe; vencê-lo no difícil desbloqueia esta skin.
	{"name": "SALVO BLINDADO", "ult_color": "ff4a34", "ultimate": "volley", "weapon": "Metralhadora Pesada", "bricks": "Caixas de munição", "hard_of": 1, "level": -1, "about": "O ECLIPSE apagou-lhe os companheiros da memória e ficou uma máquina de guerra que só conhece alvos: quatro óculos de visão noturna, blindagem reativa, arame farpado, um casulo de mísseis com dentes em cada ombro e a bandeira preta da caveira.",
		"body": "24271f", "light": "ff4a34", "shot": "ff4a34"},
	{"name": "ÓRBITA DOURADA", "ult_color": "ffc23a", "ultimate": "meteors", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "hard_of": 2, "level": -1, "about": "Olhou de mais para a anomalia, e o ECLIPSE olhou de volta. Já não faz contas às estrelas: engole-as. Traz um buraco negro a girar atrás da cabeça, a bolha rachada com o robozinho possuído lá dentro e o anel da cintura partido, com ouro em todas as rachas do fato.",
		"body": "1b1630", "light": "ffcc4a", "shot": "ffcc4a"},
	{"name": "BROTO SELVAGEM", "ult_color": "a2ff14", "ultimate": "bloom", "weapon": "Semeador", "bricks": "Jarros mecânicos", "hard_of": 3, "level": -1, "about": "Perdeu a memória, e as plantas que ele regava passaram a mandar nele. Do jarro partido saem três plantas carnívoras, as trepadeiras com espinhos enrolam-se-lhe pelo corpo, o visor ganhou dentes e nos ombros crescem cogumelos que brilham no escuro.",
		"body": "1c3020", "light": "b8ff40", "shot": "a2ff14"},
	{"name": "BIGORNA DE FORJA", "ult_color": "ff6410", "ultimate": "plating", "weapon": "Perfuradora", "bricks": "Bigornas de forja", "hard_of": 4, "level": -1, "about": "Sem memória, a máquina que carregava pesos derrete agora tudo o que apanha. O peito é a boca de uma fornalha com dentes de ferro, as costas deitam labaredas por três chaminés, a lava corre-lhe pelas rachas e ainda arrasta as correntes que partiu.",
		"body": "242020", "light": "ff8a2a", "shot": "ff7a1e"},
	{"name": "ECLIPSE RUBRO", "ult_color": "ff2447", "ultimate": "singularity", "weapon": "Foice do Eclipse", "bricks": "Monólitos do eclipse", "hard_of": 5, "level": -1, "about": "O ECLIPSE no fim da corrupção: já não é ele que segura a singularidade, é ela que o segura a ele. O peito rebentou e as veias acesas correm-lhe pelo corpo, entre os cornos brilha a lua de sangue e às costas gira um sol negro. A espada em espiral serve de cabo à Foice do Eclipse, maior do que ele.",
		"body": "1c0b10", "light": "ff4a5e", "shot": "ff2a3c"},
	{"name": "ROSCA TURBO", "ult_color": "3fb0ff", "ultimate": "sentries", "weapon": "Minigun de Rebites", "bricks": "Caixas de engrenagens", "hard_of": 6, "level": -1, "about": "Já não sabe quem é, só quer motores mais depressa. Tem um turbo de avião às costas, com quatro escapes de chama azul e dois braços a mais que acabam em serras circulares; um dos óculos estalou, o bigode ficou em lâminas e a chave inglesa ganhou dentes.",
		"body": "1c2530", "light": "5ab8ff", "shot": "3fb0ff"},
	{"name": "FAÍSCA TEMPESTADE", "ult_color": "b45cff", "ultimate": "thunder", "weapon": "Catana do Trovão", "bricks": "Geradores de Tesla", "hard_of": 7, "level": -1, "about": "Já não há caçador, só o demónio do trovão. Máscara de oni com chifres e presas, seis tambores com espigões num aro de raios à volta das costas, dois sabres cruzados e cristais da singularidade a sair das ombreiras: a tempestade ficou à solta.",
		"body": "1a1a28", "light": "c07bff", "shot": "b45cff"},
	{"name": "BATIDA NEON", "ult_color": "ff4fb0", "ultimate": "surge", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "hard_of": 8, "level": -1, "about": "Com a memória foi-se a ternura: já não cura, faz experiências. É a médica louca, de bata preta rasgada e néon cor-de-rosa, com um sorriso cosido na máscara, cinco seringas enormes de soro tóxico em leque às costas e, na prancheta, a linha do coração parada.",
		"body": "1e1929", "light": "ff6ac0", "shot": "ff4fb0"},
	{"name": "GANCHO NEGRO", "ult_color": "1fffa8", "ultimate": "plunder", "weapon": "Âncora de Guerra", "bricks": "Baús de pirata", "hard_of": 9, "level": -1, "about": "O ECLIPSE apagou-lhe o sonho de ser capitão, e o que ficou foi um fantasma do fundo do mar com um navio que não existe. Bicórnio rasgado com a caveira acesa, um papagaio só de ossos ao ombro, os tentáculos do Kraken a sair das costas e, por capa, a bandeira pirata.",
		"body": "16171d", "light": "5affc4", "shot": "3dffb4"},
	{"name": "HÉLIO POENTE", "ult_color": "ff6a2a", "ultimate": "sun_ray", "weapon": "Lança do Poente", "bricks": "Obeliscos solares", "hard_of": 10, "level": -1, "about": "O sol a pôr-se: o cavaleiro em vermelho de poente, ouro queimado e obsidiana. A auréola partiu-se, as penas arderam e no lugar do sol do peito há um buraco negro; a luz foge-lhe pelas rachas da armadura e às costas gira um sol negro enorme. A espada fez-se em chama: a Lança do Poente.",
		"body": "c8452a", "light": "ff8a2a", "shot": "ff8a2a"},
	{"name": "BIT DE ELITE", "ult_color": "ffe45c", "ultimate": "sun_beam", "weapon": "Canhão de Elite", "bricks": "Monitores retro", "hard_of": 0, "level": -1, "about": "O mesmo estudante, depois de o HÉLIO o chamar para a equipa Raio Solar: blusão azul-petróleo com néon dourado, o sol da equipa no peito, um escudo de luz em forma de transferidor no braço e asas de lâminas acesas que se abrem quando dispara o raio. O canhão tem mais uma bobina e abre a boca como um sol.",
		"body": "fff1d0", "light": "ffcf4a", "shot": "ffcf4a"},
	{"name": "MAGNUS IMPERADOR", "ult_color": "ffcf4a", "ultimate": "b_forge", "weapon": "Bazuca Solar", "bricks": "Bastiões imperiais", "hard_of": 11, "secret": true, "level": -1, "about": "A forma verdadeira do MAGNUS, o antigo braço direito do HÉLIO na equipa Raio Solar: marfim e ouro, o sol aceso no peito, a auréola inteira, a coroa de raios e a capa da equipa. Livre do ECLIPSE, luta ao lado do BIT.",
		"body": "ece6d8", "light": "ffcf4a", "shot": "ffcf4a"},
	{"name": "NOVILÚNIO", "relic_of": 5, "band": "eclipse", "boost": "ghost", "ultimate": "relic_24", "ult_color": "7f6bff", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "level": -1, "about": "Aprendeu a andar sem acender os olhos. Foi o primeiro a entrar na oficina na noite da sabotagem.", "body": "1d1b26", "light": "7f6bff", "shot": "7f6bff"},
	{"name": "PENUMBRA", "relic_of": 5, "band": "eclipse", "boost": "emp", "ultimate": "relic_25", "ult_color": "c04dff", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "level": -1, "about": "Apaga as câmaras com um pulso violeta. Guarda o único segundo de vídeo que escapou ao corte.", "body": "1d1b26", "light": "c04dff", "shot": "c04dff"},
	{"name": "UMBRA", "relic_of": 5, "band": "eclipse", "boost": "pierce", "ultimate": "relic_26", "ult_color": "ff2d6a", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "level": -1, "about": "O fio rosa que deixa nos painéis marca as máquinas onde já escondeu um chip.", "body": "1d1b26", "light": "ff2d6a", "shot": "ff2d6a"},
	{"name": "CORONA NEGRA", "relic_of": 5, "band": "eclipse", "boost": "drain", "ultimate": "relic_27", "ult_color": "ffb84a", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "level": -1, "about": "Desviava a carga dos bancos de ensaio. Uma noite, o relógio de toda a oficina parou à mesma hora.", "body": "1d1b26", "light": "ffb84a", "shot": "ffb84a"},
	{"name": "NADIR", "relic_of": 5, "band": "eclipse", "boost": "dome", "ultimate": "relic_28", "ult_color": "6c7bff", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "level": -1, "about": "Fechava os cúmplices numa cúpula azul para soldarem em segredo. Alguém ficou preso lá dentro.", "body": "2a2d38", "light": "6c7bff", "shot": "6c7bff"},
	{"name": "OCASO", "relic_of": 5, "band": "eclipse", "boost": "laser", "ultimate": "relic_29", "ult_color": "b24dff", "weapon": "Espada do Eclipse", "bricks": "Monólitos do eclipse", "level": -1, "about": "Chefiava o turno da noite. Reconhece os chips pelo corte a laser que só ele sabe fazer.", "body": "1d1b26", "light": "b24dff", "shot": "b24dff"},
	{"name": "GRUMETE", "relic_of": 9, "band": "gancho", "boost": "air", "ultimate": "relic_30", "ult_color": "5fe3d0", "weapon": "Bacamarte de Gancho", "bricks": "Baús de pirata", "level": -1, "about": "Chegou ao navio escondido num saco de velas. Hoje varre o convés com rajadas de ar.", "body": "e9e2cf", "light": "5fe3d0", "shot": "5fe3d0"},
	{"name": "VIGIA", "relic_of": 9, "band": "gancho", "boost": "sniper", "ultimate": "relic_31", "ult_color": "5fe3d0", "weapon": "Bacamarte de Gancho", "bricks": "Baús de pirata", "level": -1, "about": "Do alto do mastro, lê os números dos contentores no nevoeiro. Há um que nunca anota no diário.", "body": "1f4e6b", "light": "5fe3d0", "shot": "5fe3d0"},
	{"name": "ESCAFANDRO", "relic_of": 9, "band": "gancho", "boost": "magnet", "ultimate": "relic_32", "ult_color": "3fe0c5", "weapon": "Bacamarte de Gancho", "bricks": "Baús de pirata", "level": -1, "about": "Mergulhador do GANCHO. O íman do fato azul trouxe do fundo do porto um cofre ainda a bater.", "body": "18405a", "light": "3fe0c5", "shot": "3fe0c5"},
	{"name": "COMPASSO", "relic_of": 8, "band": "batida", "boost": "rapid", "ultimate": "relic_33", "ult_color": "ffe14a", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Marcava o ritmo na estação. Agora dá à quadrilha dez batidas para esvaziar uma banca.", "body": "2b2733", "light": "ffe14a", "shot": "ffe14a"},
	{"name": "REFRÃO", "relic_of": 8, "band": "batida", "boost": "ricochet", "ultimate": "relic_34", "ult_color": "5ffff2", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Gravava pregões para a rádio do Mercado. À noite, fá-los ecoar nas ruas erradas para despistar o guarda.", "body": "83265b", "light": "5ffff2", "shot": "5ffff2"},
	{"name": "GRAVE", "relic_of": 8, "band": "batida", "boost": "blast", "ultimate": "relic_35", "ult_color": "ff9665", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Afinava as colunas da praça. Descobriu a nota exata que faz saltar os fechos das caixas.", "body": "352058", "light": "ff9665", "shot": "ff9665"},
	{"name": "AGUDO", "relic_of": 8, "band": "batida", "boost": "stun", "ultimate": "relic_36", "ult_color": "ffea54", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Um assobio seu paralisa a ronda. A pequena luz amarela avisa os vendedores um instante antes.", "body": "e96843", "light": "ffea54", "shot": "ffea54"},
	{"name": "BATUQUE", "relic_of": 8, "band": "batida", "boost": "mortar", "ultimate": "relic_37", "ult_color": "9bfdfc", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Foi percussionista no carnaval. Atira os sacos por cima das bancas ao ritmo dos tambores.", "body": "12596a", "light": "9bfdfc", "shot": "9bfdfc"},
	{"name": "ESTRONDO", "relic_of": 8, "band": "batida", "boost": "cluster", "ultimate": "relic_38", "ult_color": "ffc46a", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Espalha moedas pelo chão para dividir a multidão. Nunca larga a primeira que ganhou a tocar.", "body": "8d2341", "light": "ffc46a", "shot": "ffc46a"},
	{"name": "REMIX", "relic_of": 8, "band": "batida", "boost": "mirror", "ultimate": "relic_39", "ult_color": "8cfeff", "weapon": "Seringa de Choque", "bricks": "Caixas de primeiros socorros", "level": -1, "about": "Comanda o assalto da mesa de mistura. Copia a sirene da polícia para dispersar a feira.", "body": "3d428e", "light": "8cfeff", "shot": "8cfeff"},
	{"name": "COMETA", "relic_of": 2, "band": "orbita", "boost": "air", "ultimate": "relic_40", "ult_color": "6ff7ff", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "A primeira peça que vendeu caiu-lhe no colo durante uma chuva de estrelas. Agora vai buscá-las ao céu.", "body": "c06a3a", "light": "6ff7ff", "shot": "6ff7ff"},
	{"name": "APOGEU", "relic_of": 2, "band": "orbita", "boost": "sniper", "ultimate": "relic_41", "ult_color": "ffc779", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "Foi vigia no Observatório. Do ponto mais alto da cúpula, distingue cobre de ferrugem numa órbita distante.", "body": "135164", "light": "ffc779", "shot": "ffc779"},
	{"name": "PERIGEU", "relic_of": 2, "band": "orbita", "boost": "drone", "ultimate": "relic_42", "ult_color": "54ffc7", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "Trava a queda de cápsulas roubadas a um palmo do chão. Diz que nunca partiu sequer um parafuso.", "body": "7e4642", "light": "54ffc7", "shot": "54ffc7"},
	{"name": "NEBULOSA", "relic_of": 2, "band": "orbita", "boost": "ghost", "ultimate": "relic_43", "ult_color": "bcfbff", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "Cruza os sensores da alfândega como um fantasma. Só o brilho azul denuncia a carga escondida.", "body": "553675", "light": "bcfbff", "shot": "bcfbff"},
	{"name": "ASTEROIDE", "relic_of": 2, "band": "orbita", "boost": "mortar", "ultimate": "relic_44", "ult_color": "7bf1ff", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "Disfarça as entregas de sucata de quedas de meteoritos. Já há uma cratera com o seu nome.", "body": "af4825", "light": "7bf1ff", "shot": "7bf1ff"},
	{"name": "ECLÍPTICA", "relic_of": 2, "band": "orbita", "boost": "magnet", "ultimate": "relic_45", "ult_color": "ffc03f", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "Traçava rotas para os rebocadores. Hoje desvia fragmentos de satélite com um campo magnético.", "body": "326767", "light": "ffc03f", "shot": "ffc03f"},
	{"name": "SATÉLITE", "relic_of": 2, "band": "orbita", "boost": "laser", "ultimate": "relic_46", "ult_color": "ff693d", "weapon": "Luneta de Plasma", "bricks": "Observatórios", "level": -1, "about": "O último sinal da estação perdida vem do seu peito. Usa-o para orientar os contrabandistas.", "body": "b8c2c1", "light": "ff693d", "shot": "ff693d"},
	{"name": "CENTELHA", "relic_of": 7, "band": "faisca", "boost": "stun", "ultimate": "relic_47", "ult_color": "fff35a", "weapon": "Bobina de Tesla", "bricks": "Geradores de Tesla", "level": -1, "about": "Reparava os candeeiros da avenida. Agora dá um choque no primeiro e o bairro apaga-se em cadeia.", "body": "2a2a2e", "light": "fff35a", "shot": "fff35a"},
	{"name": "RELÂMPAGO", "relic_of": 7, "band": "faisca", "boost": "rapid", "ultimate": "relic_48", "ult_color": "76ffff", "weapon": "Bobina de Tesla", "bricks": "Geradores de Tesla", "level": -1, "about": "Liga e desliga os postes tão depressa que os contadores ficam para trás. Vende cada segundo roubado.", "body": "f5ad25", "light": "76ffff", "shot": "76ffff"},
	{"name": "CHISPA", "relic_of": 7, "band": "faisca", "boost": "emp", "ultimate": "relic_49", "ult_color": "fafa69", "weapon": "Bobina de Tesla", "bricks": "Geradores de Tesla", "level": -1, "about": "O pulso que desligou a Central também apagou a sua memória. Segue as marcas amarelas que deixou.", "body": "50335e", "light": "fafa69", "shot": "fafa69"},
	{"name": "TROVÃO", "relic_of": 7, "band": "faisca", "boost": "blast", "ultimate": "relic_50", "ult_color": "94ffee", "weapon": "Bobina de Tesla", "bricks": "Geradores de Tesla", "level": -1, "about": "Foi expulso da equipa de manutenção por rebentar fusíveis. O bando paga-lhe precisamente para isso.", "body": "303f56", "light": "94ffee", "shot": "94ffee"},
	{"name": "CURTO-CIRCUITO", "relic_of": 7, "band": "faisca", "boost": "drain", "ultimate": "relic_51", "ult_color": "e5ff75", "weapon": "Bobina de Tesla", "bricks": "Geradores de Tesla", "level": -1, "about": "Coleciona a última luz de cada bairro em baterias numeradas. Só lhe falta a da própria Central.", "body": "961f51", "light": "e5ff75", "shot": "e5ff75"},
	{"name": "DÍZIMO", "relic_of": 11, "band": "magnus", "boost": "blast", "ultimate": "relic_52", "ult_color": "ff6a3a", "weapon": "Manopla Imperial", "bricks": "Bastiões imperiais", "level": -1, "about": "Começou a cobrar portagens numa rua sem saída. A primeira loja a recusar ainda tem a montra estalada.", "body": "5a1f2a", "light": "ff6a3a", "shot": "ff6a3a"},
	{"name": "MURALHA", "relic_of": 11, "band": "magnus", "boost": "walls", "ultimate": "relic_53", "ult_color": "ffe281", "weapon": "Manopla Imperial", "bricks": "Bastiões imperiais", "level": -1, "about": "Ergue uma parede à porta de quem não paga. Chama-lhe proteção contra o vento.", "body": "8a3c35", "light": "ffe281", "shot": "ffe281"},
	{"name": "TITÃ", "relic_of": 11, "band": "magnus", "boost": "immune", "ultimate": "relic_54", "ult_color": "ff8b52", "weapon": "Manopla Imperial", "bricks": "Bastiões imperiais", "level": -1, "about": "Era porteiro de discoteca. Nem o frio nem os choques o fazem sair da frente de uma loja em dívida.", "body": "322337", "light": "ff8b52", "shot": "ff8b52"},
	{"name": "COLOSSO", "relic_of": 11, "band": "magnus", "boost": "thorns", "ultimate": "relic_55", "ult_color": "ff594e", "weapon": "Manopla Imperial", "bricks": "Bastiões imperiais", "level": -1, "about": "O antigo guarda do cofre reveste de espinhos as portas que devia proteger. Guarda os recibos lá dentro.", "body": "70492f", "light": "ff594e", "shot": "ff594e"},
	{"name": "SINETE", "relic_of": 11, "band": "magnus", "boost": "pierce", "ultimate": "relic_56", "ult_color": "ffcd55", "weapon": "Manopla Imperial", "bricks": "Bastiões imperiais", "level": -1, "about": "Veste as cores de um reino que nunca existiu. Fura cada recibo pago com o selo dos Cobradores.", "body": "621b45", "light": "ffcd55", "shot": "ffcd55"},
	{"name": "OBUS", "relic_of": 1, "band": "salvo", "boost": "mortar", "ultimate": "relic_57", "ult_color": "ff9a3a", "weapon": "Metralhadora Pesada", "bricks": "Caixas de munição", "level": -1, "about": "Passou a viver entre as pilhas de sucata depois da deserção. Atira recados por cima dos muros.", "body": "b39a6a", "light": "ff9a3a", "shot": "ff9a3a"},
	{"name": "MORTEIRO", "relic_of": 1, "band": "salvo", "boost": "cluster", "ultimate": "relic_58", "ult_color": "ffea70", "weapon": "Metralhadora Pesada", "bricks": "Caixas de munição", "level": -1, "about": "Abandonou o quartel com uma mala de peças soltas. Espalha-as à primeira sirene para cobrir a fuga.", "body": "8e482e", "light": "ffea70", "shot": "ffea70"},
	{"name": "RAJADA", "relic_of": 1, "band": "salvo", "boost": "rapid", "ultimate": "relic_59", "ult_color": "52edee", "weapon": "Metralhadora Pesada", "bricks": "Caixas de munição", "level": -1, "about": "Fugiu no último comboio de carga. Reconhece os antigos companheiros pelo ritmo de dez pancadas no metal.", "body": "574337", "light": "52edee", "shot": "52edee"},
	{"name": "PORCA", "relic_of": 6, "band": "rosca", "boost": "weld", "ultimate": "relic_60", "ult_color": "ffb25a", "weapon": "Minigun de Rebites", "bricks": "Caixas de engrenagens", "level": -1, "about": "Soldava cascos nas Docas. Agora apaga com solda os números de série dos carros roubados.", "body": "4a4f55", "light": "ffb25a", "shot": "ffb25a"},
	{"name": "ANILHA", "relic_of": 6, "band": "rosca", "boost": "rebuild", "ultimate": "relic_61", "ult_color": "8affed", "weapon": "Minigun de Rebites", "bricks": "Caixas de engrenagens", "level": -1, "about": "Desmonta um carro e monta dois com o que sobra. O dono original costuma reconhecer a buzina.", "body": "a44520", "light": "8affed", "shot": "8affed"},
	{"name": "PARAFUSO", "relic_of": 6, "band": "rosca", "boost": "magnet", "ultimate": "relic_62", "ult_color": "ffb333", "weapon": "Minigun de Rebites", "bricks": "Caixas de engrenagens", "level": -1, "about": "O íman da oficina puxou um carro inteiro do cais. Desde então, só trabalha com a maré baixa.", "body": "1e595e", "light": "ffb333", "shot": "ffb333"},
	{"name": "ALVORADA", "relic_of": 10, "band": "helio", "boost": "laser", "ultimate": "relic_63", "ult_color": "ff7a4a", "weapon": "Espada Solar", "bricks": "Obeliscos solares", "level": -1, "about": "Acende o primeiro espelho da praça ao nascer do sol. Acredita que um dia HÉLIO vai responder ao sinal.", "body": "f2e9e0", "light": "ff7a4a", "shot": "ff7a4a"},
	{"name": "ZÉNITE", "relic_of": 10, "band": "helio", "boost": "sniper", "ultimate": "relic_64", "ult_color": "fff6b5", "weapon": "Espada Solar", "bricks": "Obeliscos solares", "level": -1, "about": "Mede as sombras ao meio-dia. Se uma delas falha por um milímetro, corrige a cerimónia com um disparo de luz.", "body": "bc5430", "light": "fff6b5", "shot": "fff6b5"},
	{"name": "AURÉOLA", "relic_of": 10, "band": "helio", "boost": "immune", "ultimate": "relic_65", "ult_color": "ff9b5b", "weapon": "Espada Solar", "bricks": "Obeliscos solares", "level": -1, "about": "Passou uma noite gelada a guardar a chama do culto. Desde então, o gelo não se agarra à carapaça branca.", "body": "773447", "light": "ff9b5b", "shot": "ff9b5b"},
	{"name": "SEMENTE", "relic_of": 3, "band": "broto", "boost": "rebuild", "ultimate": "relic_66", "ult_color": "d6ff6a", "weapon": "Semeador", "bricks": "Jarros mecânicos", "level": -1, "about": "Recuperou uma flor extinta numa lata velha. Agora esconde mudas raras nos tijolos ocos da Estufa.", "body": "5a3a7a", "light": "d6ff6a", "shot": "d6ff6a"},
	{"name": "RAIZ", "relic_of": 3, "band": "broto", "boost": "thorns", "ultimate": "relic_67", "ult_color": "f5db4e", "weapon": "Semeador", "bricks": "Jarros mecânicos", "level": -1, "about": "Cresceu entre roseiras de contrabando. Enrola os espinhos à volta dos vasos mais valiosos.", "body": "824067", "light": "f5db4e", "shot": "f5db4e"},
	{"name": "MALHO", "relic_of": 4, "band": "bigorna", "boost": "walls", "ultimate": "relic_68", "ult_color": "ff8a3a", "weapon": "Perfuradora", "bricks": "Bigornas de forja", "level": -1, "about": "Ergue divisórias com o metal acabado de fundir. Quando arrefecem, já falta metade do stock.", "body": "3a3634", "light": "ff8a3a", "shot": "ff8a3a"},
	{"name": "TENAZ", "relic_of": 4, "band": "bigorna", "boost": "freeze", "ultimate": "relic_69", "ult_color": "7cfbff", "weapon": "Perfuradora", "bricks": "Bigornas de forja", "level": -1, "about": "Arrefece lingotes num instante para os levar sem luvas. O gelo no chão da Forja denuncia o caminho.", "body": "34505b", "light": "7cfbff", "shot": "7cfbff"},
	{"name": "RASTO", "relic_of": 0, "band": "bit", "boost": "rapid", "ultimate": "relic_70", "ult_color": "4ab8ff", "weapon": "Canhão de Braço", "bricks": "Monitores retro", "level": -1, "about": "A carapaça branca era de um protótipo de entregas. Aprende cada curva da avenida em dez impulsos.", "body": "f4f4f2", "light": "4ab8ff", "shot": "4ab8ff"},
	{"name": "ATALHO", "relic_of": 0, "band": "bit", "boost": "ricochet", "ultimate": "relic_71", "ult_color": "56ffeb", "weapon": "Canhão de Braço", "bricks": "Monitores retro", "level": -1, "about": "Perdeu a primeira corrida por um centímetro. Agora faz ricochete nas esquinas para cortar caminho.", "body": "bf2443", "light": "56ffeb", "shot": "56ffeb"},
]
# The robots in the game: the twenty-four of the new design (the twelve and their hard-mode versions). The forty-eight fillers
# of the old one (24 to 71, with their relics and their side episodes) left it until they are drawn again; their entries stay,
# so no number changes and a save that had them keeps them.
static var in_game := 24
# Testing build: every skin can be worn without beating its boss first. Set to false to
# earn them again; the bosses you have beaten are saved either way.
const UNLOCK_ALL_FOR_TESTS = false
# Saves written by the old unlocked test builds have every pilot already won. The demo
# refuses to read them, so a run starts with the standard pilot alone.
const SAVE_VERSION = 2

var config_path = CONFIG_PATH
var unlock_all = UNLOCK_ALL_FOR_TESTS
var defeated: Array = []
# Skins won but not yet opened in the panel: the menu points at them until it is.
var seen: Array = []
var selected = 0
# Story mode: who has fallen, "n<skin>" in NORMAL and "h<skin>" in DIFÍCIL.
var story_won: Array = []

static func colors(index: int, team_color: Color, boss_tint: bool = false) -> Dictionary:
	# boss_tint: campaign bosses fight in their team's red until beaten.
	if boss_tint:
		return {"body": team_color.darkened(0.3), "light": team_color.lightened(0.3), "shot": team_color}
	var entry: Dictionary = CATALOG[clampi(index, 0, CATALOG.size() - 1)]
	return {
		"body": Color(entry.body) if entry.body != "" else team_color,
		"light": Color(entry.light) if entry.light != "" else team_color.lightened(0.3),
		"shot": Color(entry.shot) if entry.shot != "" else team_color,
	}

static func ultimate_color(index: int) -> String:
	# A hard-mode skin paints its ultimate in a colour of its own ("" keeps the power's).
	if index >= 0 and index < CATALOG.size():
		return String(CATALOG[index].get("ult_color", ""))
	return ""

static func base_of(index: int) -> int:
	# A hard-mode skin sounds and plays like its boss.
	if index >= 0 and index < CATALOG.size():
		return int(CATALOG[index].get("relic_of", CATALOG[index].get("hard_of", index)))
	return index

static func hard_of_boss(boss: int) -> int:
	# The hard-mode skin of a boss, or -1.
	for index in range(CATALOG.size()):
		if int(CATALOG[index].get("hard_of", -1)) == boss:
			return index
	return -1

static func boss_skin(level: int) -> int:
	# The skin worn by the boss of campaign level `level` (1-10), or -1.
	for index in range(CATALOG.size()):
		if CATALOG[index].level == level and level > 0:
			return index
	return -1

func is_unlocked(index: int) -> bool:
	return index >= 0 and index < in_game and (unlock_all or index == 0 or defeated.has(index))

func unseen() -> Array:
	# Won and not yet looked at. The starter pilot is never news.
	return range(in_game).filter(func(i): return i > 0 and is_unlocked(i) and not seen.has(i))

func mark_seen() -> void:
	for index in range(in_game):
		if is_unlocked(index) and not seen.has(index):
			seen.append(index)

func unlocked_count() -> int:
	return range(in_game).filter(is_unlocked).size()

func defeat(index: int) -> bool:
	# Returns true when beating this boss unlocked its skin for the first time.
	if index <= 0 or index >= in_game or is_unlocked(index):
		return false
	defeated.append(index)
	return true

func select(index: int) -> bool:
	if not is_unlocked(index):
		return false
	selected = index
	return true

func load_preferences() -> void:
	var config = ConfigFile.new()
	if config.load(config_path) != OK:
		return
	if int(config.get_value("skins", "version", 1)) < SAVE_VERSION:
		return
	if config.has_section("_security") and not SecurityGuard.verify_config(config, "skins"):
		# Detectado arquivo de save adulterado por mod / hex editor
		return
	defeated = []
	for index in Array(config.get_value("skins", "defeated", [])):
		if index is int and index > 0 and index < CATALOG.size() and not defeated.has(index):
			defeated.append(index)
	story_won = Array(config.get_value("skins", "story_won", [])).filter(func(k): return k is String)
	seen = Array(config.get_value("skins", "seen", [])).filter(func(i): return i is int and i >= 0 and i < CATALOG.size())
	var saved = int(config.get_value("skins", "selected", 0))
	selected = saved if is_unlocked(saved) else 0

func save_preferences() -> Error:
	var config = ConfigFile.new()
	config.set_value("skins", "version", SAVE_VERSION)
	config.set_value("skins", "defeated", defeated)
	config.set_value("skins", "seen", seen)
	config.set_value("skins", "story_won", story_won)
	config.set_value("skins", "selected", selected)
	SecurityGuard.sign_config(config, "skins")
	return config.save(config_path)

func platinum() -> bool:
	# Every robot in the game, won.
	return range(1, in_game).all(func(i): return defeated.has(i))

func complete_band(band: String) -> bool:
	# The bands are the fillers': with them out of the game, none can be completed.
	var members := range(24, in_game).filter(func(i): return CATALOG[i].band == band)
	return not members.is_empty() and members.all(func(i): return defeated.has(i))

func profile_title() -> String:
	if platinum():
		return "PLATINA"
	for i in [selected] + defeated:
		if i >= 24 and i < in_game and complete_band(CATALOG[i].band):
			return CATALOG[i].band
	return ""
