"""O roteiro novo da Temporada 1 (História NORMAL), quadro a quadro: o texto dos balões e a encenação. É daqui que saem as folhas.

Os acontecimentos, a ordem e os desfechos são os de scripts/story/story_script.gd. As falas foram reescritas para os robôs de agora
(as regras de cada um estão no cimo de tools/blender/<nome>_novo.py): o ROSCA é o velho engenheiro rezingão, a BIGORNA uma escavadora,
o GANCHO um rapaz que sonha ser capitão, a FAÍSCA um caçador de tempestades com hábitos de ninja, o MAGNUS um herói sem memória.
"""
CAPS, _cap = {}, None


def cap(chave, etiqueta, titulo, luz, arena, tam=128, parte=""):
    global _cap
    _cap = CAPS[chave] = dict(chave=chave, etiqueta=etiqueta, titulo=titulo, luz=luz, arena=arena, tam=tam, paginas=[], parte=parte)


def pag(*filas):
    """Uma folha: (altura, quadro) ou (altura, coluna, quadro, quadro)."""
    _cap["paginas"].append([(f[0], 0, [f[1]]) if len(f) == 2 else (f[0], f[1], list(f[2:])) for f in filas])


CAM = ("az", "el", "rola", "lente", "folga", "sobe", "giro", "sep", "lado", "dist", "z")


def _q(cena, resto):
    q = dict(cena=cena, falas=[], leg=[], som=[], livre=[], fundo=None, cara=None, luz=None, foco=None, efeito=None)
    q.update(resto)
    return q


def robo(nome, d=None, e=None, **o):
    return (nome, d, e, o)


def so(quem, plano="busto", x=0.5, gira=0, **o):
    """Um robô. O que for de câmara (az, el, rola, lente, folga, sobe) separa-se sozinho."""
    cam = {k: o.pop(k) for k in CAM if k in o}
    return _q(("solo", quem, dict(plano=plano, x=x, gira=gira, **cam)), o)


def par(a, b, plano="meio", **o):
    cam = {k: o.pop(k) for k in CAM if k in o}
    return _q(("dois", a, b, dict(plano=plano, **cam)), o)


def ombro(frente, fundo, plano="busto", **o):
    cam = {k: o.pop(k) for k in CAM + ("x",) if k in o}
    return _q(("ombro", frente, fundo, dict(plano=plano, **cam)), o)


def fn(nome, *args, **o):
    """Um quadro encenado à mão (t1.py)."""
    return _q(("fn", nome, args), o)


def vista(**o):
    """Só o cenário."""
    return _q(None, o)


S, T, G = {"tipo": "sombra"}, {"tipo": "tele"}, {"tipo": "grito"}
FORA = {"de": (0.5, -0.2)}
VOZ = lambda x=0.5, y=-0.1, **k: {"tipo": "grito", "de": (x, y), **k}
TEL = lambda x=0.5, y=1.05, **k: {"tipo": "tele", "de": (x, y), **k}

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-C04", "CAPÍTULO 4", "A TAÇA", "estadio", "estadio")
pag((0.32, vista(fundo=("estadio-noite-1", (0.10, 0.0, 0.92, 1.0)), leg=["Na noite seguinte, o Estádio de Voltara enche. Cem mil lugares, e nem um vazio."])),
    (0.38, so(robo("voltz", "festa", "microfone", humor="orgulho", pes="aberto"), "inteiro", 0.5, 0, el=-5, fundo=("estadio-noite-2", None), efeito="holofotes",
              falas=[("voltz", "Senhoras e senhores, robôs de todas as idades… Bem-vindos à Taça Charge Arena!", G)])),
    (0.30, so(robo("voltz", "aponta", "microfone", humor="inclina"), "busto", 0.34, 14, rola=-4, fundo=("estadio-noite-2", None), foco="roxo",
              falas=[("voltz", "Eu sou o VOLTZ, a vossa voz na arena. Este ano há arenas novas, poderes novos… e o maior prémio de sempre!")])))
pag((0.33, so(robo("voltz", "dois_dedos", "microfone", humor="calmo"), "busto", 0.66, -14, rola=3, fundo=("estadio-noite-2", None), cara="calmo",
              falas=[("voltz", "As regras não mudam: parte a muralha do rival e mete-lhe a bola na baliza. Dois golos, e passas à ronda seguinte.")])),
    (0.31, fn("tijolos_taca", luz="sonho", fundo=("estadio-noite-2", None), foco="ouro", efeito="reticula",
              falas=[("voltz", "Cada tijolo que partires vale créditos. Troca-os por habilidades na LOJA DE PODERES.", {"sem_cauda": 1, "em": (0.30, 0.18)})])),
    (0.36, so(robo("helio", "ergue", None, humor="orgulho"), "meio", 0.62, -10, el=-14, rola=-4, fundo=("estadio-noite-3", (0.0, 0.0, 0.62, 1.0)), foco="ouro",
              falas=[("voltz", "Na tribuna de honra, o campeão em título. O cavaleiro do sol… o HÉLIO!", VOZ(-0.05, 0.3))])))
pag((0.34, so(robo("helio", "peito", None, humor="calmo"), "busto", 0.36, 16, fundo=("estadio-noite-3", (0.0, 0.0, 0.62, 1.0)),
              falas=[("helio", "Boa sorte a todos. Que vença quem lutar com honra.")])),
    (0.32, fn("vulto_tribuna", luz="vulto", fundo=("estadio-noite-3", (0.30, 0.0, 1.0, 1.0)), leg=["Na outra ponta da tribuna, um vulto escuro não aplaude."])),
    (0.34, fn("vulto_perto", luz="vulto", fundo=("estadio-noite-3", (0.30, 0.0, 1.0, 1.0)),
              falas=[("eclipse", "Honra… Uma palavra bonita para quem nunca teve de lutar por nada.", S)])))
pag((0.33, par(robo("bit", "cair", "nuca", humor="calmo"), robo("batida", "peito", None, humor="calmo"), "meio", giro=30, el=3, fundo=("estadio-noite-2", None), cara={"bit": "calmo", "batida": "contente"},
              falas=[("voltz", "Hoje há combates em todas as arenas da cidade. E há um estreante de quem toda a gente já fala!", VOZ(0.5, -0.1))])),
    (0.33, so(robo("bit", "aponta_eu" if False else "peito", "abre", humor="recua"), "busto", 0.40, 10, rola=5, fundo=("estadio-noite-2", None), cara="assustado", foco="ciano",
              falas=[("bit", "Um estreante de quem toda a gente fala? …Ai. Sou eu.")])),
    (0.34, so(robo("batida", "abre", None, humor="ri"), "busto", 0.62, -16, fundo=("estadio-noite-2", None), cara="contente",
              falas=[("batida", "Respira. Tens cabeça, lembras-te?")])))
pag((0.32, so(robo("rosca", "cruza", "cruza", humor="desconfia"), "meio", 0.64, -16, el=-8, rola=3, fundo=("oficina-frente", None), luz="oficina", foco="ouro",
              falas=[("voltz", "Na Oficina do Relógio, o velho mestre das roscas… ROSCA!", VOZ(-0.02, 0.2))])),
    (0.32, so(robo("bit", "punho", "punhos", humor="firme"), "meio", 0.36, 16, el=-8, rola=-3, fundo=("estadio-noite-2", None), foco="ciano", cara="decidido",
              falas=[("voltz", "Contra o estudante de engenharia… BIT!", VOZ(1.02, 0.2))])),
    (0.36, so(robo("voltz", "ergue", "microfone", humor="ri"), "busto", 0.5, 4, el=-12, rola=-6, fundo=("estadio-noite-2", None), foco="roxo", cara="surpreso",
              falas=[("voltz", "Que comece o combate!", {**G, "tam": 50})])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R01-A", "RONDA 1", "ROSCA", "oficina", "oficina", parte="antes")
pag((0.28, vista(fundo=("oficina-geral", None), leg=[("Oficina do Relógio, no alto da torre. Aqui, as engrenagens nunca param.", "be")])),
    (0.27, so(robo("rosca", "anca", "aponta", humor="inclina"), "busto", 0.68, -18, rola=3, fundo=("oficina-frente", None),
              falas=[("rosca", "Um estudante? No meu tempo, antes de pegar num canhão, varria-se a oficina.")])),
    (0.23, so(robo("bit", "nuca", "cair", humor="calmo"), "busto", 0.34, 18, fundo=("oficina-lado2", None), cara="contente",
              falas=[("bit", "O mestre ROSCA! Estudei pelos seus manuais. Os três volumes.")])),
    (0.22, so(robo("rosca", "cruza", "cruza", humor="orgulho"), "busto", 0.62, -12, el=-8, fundo=("oficina-frente", None),
              falas=[("rosca", "Hmpf. Então sabes que as minhas sentinelas disparam sozinhas. Aperta bem os parafusos, miúdo.")])))
cap("T1-R01-D", "RONDA 1", "ROSCA", "oficina", "oficina", parte="depois")
pag((0.36, fn("sentinelas", fundo=("oficina-frente", None), cara={"bit": "aflito"}, efeito="fogo_sentinelas", som=[("RATATATA!", 0.62, 0.20, 118, -8, "fogo")])),
    (0.27, so(robo("bit", {"pulso": (0.46, 1.10, 0.16), "palma": (-1, 0, 0), "cotovelo": (1, 0.1, 1), "mao": "punho"}, "punho", pes="corre", humor="inclina"), "meio", 0.40, 62, rola=-7, fundo=("oficina-lado2", None),
              efeito="corrida", cara="decidido", falas=[("bit", "Viram-se sempre para o último tiro… Então atiro daqui, e saio!")])),
    (0.37, fn("abre_muralha", "rosca", 0, fundo=("oficina-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.70, 0.84, 150, -6, "ouro")])))
pag((0.24, so(robo("rosca", "nuca", "cair", humor="recua"), "busto", 0.66, -14, fundo=("oficina-frente", None),
              falas=[("rosca", "Com um canhão de fábrica… Estudaste mesmo, hein?")])),
    (0.21, so(robo("bit", "dedo", "cair", humor="calmo"), "busto", 0.34, 16, fundo=("oficina-lado2", None), cara="contente",
              falas=[("bit", "As sentinelas viram-se para o último tiro. É só nunca lhes dar esse lado.")])),
    (0.23, par(robo("bit", "cair", "cair", humor="firme"), robo("rosca", "convida", "anca", humor="ri"), "busto", giro=40, sep=1.25, fundo=("oficina-lado", None), cara={"bit": "contente"},
              falas=[("rosca", "Quarenta anos de oficina, e nunca ninguém reparou nisso. Tens futuro, miúdo.")])),
    (0.32, 0.52, so(robo("rosca", "dedo", "anca", humor="inclina"), "busto", 0.5, 8, fundo=("oficina-frente", None),
              falas=[("rosca", "A seguir é o SALVO. Quatro mísseis ao acaso. Nunca fiques parado.")]),
     so(robo("batida", "punho", None, humor="ri"), "cara", 0.5, -8, fundo=("treino-frente", None), luz="dia", cara="contente",
              falas=[("batida", "Primeira vitória! Passa pela LOJA DE PODERES.", {"tipo": "tele"})])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R02-A", "RONDA 2", "SALVO", "farol", "farol", parte="antes")
pag((0.28, vista(fundo=("farol-geral", None), leg=[("Baía do Farol. A arena fica no fundo do mar, à luz do farol.", "be")])),
    (0.27, so(robo("salvo", "punhos", "punhos", humor="orgulho"), "meio", 0.66, -14, el=-6, fundo=("farol-frente", None),
              falas=[("salvo", "Sargento SALVO, artilharia de assalto. Nome e posto, recruta!", G)])),
    (0.23, so(robo("bit", "continencia", "cair", humor="recua"), "busto", 0.36, 18, rola=-3, fundo=("farol-tras", None), cara="aflito",
              falas=[("bit", "BIT… estudante. Do terceiro ano… meu sargento?")])),
    (0.22, so(robo("salvo", "aponta", "punhos", humor="inclina"), "busto", 0.66, -16, rola=4, fundo=("farol-frente", None),
              falas=[("salvo", "Serve. Quatro mísseis prontos. Em posição!")])))
cap("T1-R02-D", "RONDA 2", "SALVO", "farol", "farol", parte="depois")
pag((0.38, fn("misseis", fundo=("farol-frente", None), cara={"bit": "aflito"}, efeito="misseis", som=[("FUUUM!", 0.80, 0.14, 130, 8, "fogo")],
              falas=[("bit", "Nunca parado. Nunca parado. Nunca parado…", {"em": (0.26, 0.16)})])),
    (0.27, so(robo("bit", "mira", "punhos", arma=1.0, humor="inclina", pes="luta"), "busto", 0.34, 40, rola=-5, fundo=("farol-tras", None), efeito="fumo_atras", cara="decidido",
              falas=[("bit", "Agora!", G)])),
    (0.35, fn("abre_muralha", "salvo", 1, fundo=("farol-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.30, 0.84, 150, 5, "ouro")])))
pag((0.34, so(robo("salvo", "continencia", "punhos", humor="orgulho"), "meio", 0.60, -12, el=-5, fundo=("farol-frente", None),
              falas=[("salvo", "Manobras limpas. Não desperdiçaste um único tiro.")])),
    (0.33, par(robo("bit", "continencia", "cair", humor="firme"), robo("salvo", "cair", "punhos", humor="firme"), "meio", giro=42, sep=1.6, fundo=("farol-lado", None), cara={"bit": "contente"},
              falas=[("salvo", "Servi vinte anos. Sei reconhecer um soldado, mesmo com mochila de estudante.")])),
    (0.33, so(robo("salvo", "dedo", "anca", humor="inclina"), "busto", 0.64, -14, rola=3, fundo=("farol-frente", None),
              falas=[("salvo", "Próximo alvo: a BIGORNA, na mina. Quando se blindar, espera. Guarda os golpes fortes para quando a blindagem cair.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R03-A", "RONDA 3", "BIGORNA", "mina", "mina", parte="antes")
pag((0.28, vista(fundo=("mina-geral", None), leg=[("Mina Profunda. Cá em baixo, até o eco pesa.", "be")])),
    (0.28, so(robo("bigorna", "abre", "ergue", humor="orgulho", pes="aberto"), "meio", 0.62, -12, el=-10, fundo=("mina-frente", None),
              falas=[("bigorna", "Quarenta quilos, e nem os sinto. E tu, lata… quanto pesas?")])),
    (0.21, so(robo("bit", "anca", "abre", humor="calmo"), "busto", 0.36, 16, fundo=("mina-tras", None), cara="contente",
              falas=[("bit", "Menos. Por isso corro mais depressa.")])),
    (0.23, so(robo("bigorna", "punhos", None, humor="inclina"), "busto", 0.62, -10, el=-6, rola=4, fundo=("mina-frente", None),
              falas=[("bigorna", "Hmpf. Vamos ver se também dobras mais depressa.")])))
cap("T1-R03-D", "RONDA 3", "BIGORNA", "mina", "mina", parte="depois")
pag((0.36, fn("blindagem", fundo=("mina-frente", None), cara={"bit": "aflito"}, efeito="ricochete", som=[("CLANG!", 0.70, 0.18, 150, -6, "aco")],
              falas=[("bit", "Não passa nada… Calma. Ainda não.", {"em": (0.26, 0.14)})])),
    (0.27, so(robo("bigorna", "punhos", None, humor="recua"), "busto", 0.62, -8, rola=-4, fundo=("mina-frente", None), efeito="chapas",
              leg=[("Sete segundos depois, a couraça cai.", "ce")], falas=[("bit", "Agora sim!", {**G, "de": (-0.02, 0.7)})])),
    (0.37, fn("abre_muralha", "bigorna", 2, fundo=("mina-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.72, 0.84, 150, -5, "ouro")])))
pag((0.34, par(robo("bit", "convida", "cair", humor="firme"), robo("bigorna", "convida", None, humor="firme"), "meio", giro=48, sep=1.75, fundo=("mina-lado", None), cara={"bit": "contente"},
              falas=[("bigorna", "Martelaste bem, lata. Levas o meu respeito.")])),
    (0.33, so(robo("bigorna", "anca", None, humor="abatido"), "busto", 0.62, -14, fundo=("mina-frente", None),
              falas=[("bigorna", "E uma notícia de que não vais gostar. Já vi a lista da próxima ronda.")])),
    (0.33, 0.46, so(robo("bit", "peito", "cair", humor="curioso"), "busto", 0.5, 12, fundo=("mina-tras", None), cara="surpreso", falas=[("bit", "Quem é?")]),
     so(robo("bigorna", "cair", None, humor="abatido"), "cara", 0.5, 24, fundo=("mina-frente", None), falas=[("bigorna", "Vais saber esta noite. Dorme, se conseguires.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-I01", "INTERLÚDIO", "A OFICINA", "quarto", "quarto", tam=120)
pag((0.40, fn("oficina_noite", cara={"bit": "aflito"}, leg=[("Casa do BIT, 23:40. Três vitórias, três reparações.", "be")])),
    (0.30, fn("oficina_braco", cara={"bit": "semicerrado"}, falas=[("bit", "A este ritmo, gasto o prémio em parafusos antes de o ganhar.")])),
    (0.30, fn("oficina_duvida", luz="portatil", cara={"bit": "triste:0:-0.1"}, falas=[("bit", "Se calhar sou só um estudante a brincar aos pilotos. Um robô de série no sítio errado.")])))
pag((0.30, fn("oficina_tele", cara={"bit": "aflito"}, falas=[("tele", "O número para que ligou não está disponível.", TEL(0.44, 0.60))],
              leg=[("A BATIDA sabe sempre o que dizer. Hoje, não atende.", "ce")])),
    (0.32, fn("oficina_radio", falas=[("radio", "Boletim da noite! Ronda quatro: o estudante BIT… contra a médica do circuito, a BATIDA!", TEL(0.50, 0.62))])),
    (0.38, fn("oficina_choque", foco="ciano", cara={"bit": "assustado"}, falas=[("bit", "A BATIDA? Ela inscreveu-se… e não me disse nada.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R04-A", "RONDA 4", "BATIDA", "laboratorio", "laboratorio", parte="antes")
pag((0.33, vista(fundo=("laboratorio-geral", None), leg=[("Laboratório de Cristal. Pela primeira vez, nenhum dos dois sabe o que dizer.", "be")])),
    (0.34, par(robo("bit", "cair", "cair", humor="abatido"), robo("batida", "peito", None, humor="abatido"), "meio", giro=40, sep=2.2, fundo=("laboratorio-lado", None), cara={"bit": "triste", "batida": "triste"},
              falas=[("batida", "Desculpa não te ter atendido. Não sabia como te dizer.")])),
    (0.33, so(robo("bit", "abre", "cair", humor="recua"), "busto", 0.36, 18, fundo=("laboratorio-tras", None), cara="aflito",
              falas=[("bit", "Que também te inscreveste? Podias ter dito, BATIDA.")])))
pag((0.38, so(robo("batida", "peito", None, humor="abatido"), "busto", 0.64, -16, fundo=("laboratorio-frente", None), cara="pena",
              falas=[("batida", "A enfermaria fecha no fim do ano. Sem o prémio, ninguém trata dos pilotos."), ("batida", "Também tenho as minhas propinas.")])),
    (0.27, so(robo("bit", "punho", "punhos", humor="firme"), "busto", 0.36, 14, fundo=("laboratorio-tras", None), cara="decidido", falas=[("bit", "Então não te vou facilitar.")])),
    (0.35, so(robo("batida", "mira", None, arma=1.0, humor="inclina", pes="luta"), "meio", 0.62, -30, rola=4, fundo=("laboratorio-frente", None), cara="decidido", foco="rubro",
              falas=[("batida", "Era o que eu queria ouvir. Luta a sério. No fim, trato-te das mazelas.")])))
cap("T1-R04-D", "RONDA 4", "BATIDA", "laboratorio", "laboratorio", parte="depois")
pag((0.38, fn("duelo", "batida", fundo=("laboratorio-lado", None), cara={"bit": "decidido", "batida": "decidido"}, efeito="choque_tiros", som=[("TUM-TUM! TUM-TUM!", 0.70, 0.15, 74, -5, "rubro")])),
    (0.26, so(robo("bit", "mira", "punhos", arma=1.0, humor="inclina"), "cara", 0.40, 34, rola=-5, fundo=("laboratorio-tras", None), cara="fechado",
              falas=[("bit", "Desculpa, BATIDA.")])),
    (0.36, fn("abre_muralha", "batida", 0, fundo=("laboratorio-frente", None), cara={"bit": "decidido", "batida": "surpreso"}, efeito="tiro_golo", som=[("GOLO!", 0.70, 0.84, 150, -6, "ouro")])))
pag((0.34, par(robo("bit", "convida", "cair", humor="inclina"), robo("batida", "convida", None, humor="ri"), "meio", giro=56, sep=1.15, fundo=("laboratorio-lado", None), cara={"bit": "contente", "batida": "contente"},
              falas=[("batida", "Se tinha de perder, ainda bem que foi contigo.")])),
    (0.31, so(robo("bit", "abre", "cair", humor="calmo"), "busto", 0.36, 16, fundo=("laboratorio-tras", None), cara="aflito", falas=[("bit", "E a enfermaria?")])),
    (0.35, so(robo("batida", "dedo", None, humor="inclina"), "busto", 0.64, -14, fundo=("laboratorio-frente", None), cara="serio",
              falas=[("batida", "Ganha a Taça e logo se vê. Agora a sério: chegam-me pilotos com avarias que não são de combate.")])))
pag((0.35, fn("pilotos_avariados", luz="portatil", fundo=("laboratorio-frente", None), falas=[("batida", "Fios cortados. Chips que ninguém pôs lá. E todos iam enfrentar a equipa do ECLIPSE.", {"sem_cauda": 1})])),
    (0.32, so(robo("batida", "peito", None, humor="inclina"), "cara", 0.62, -10, rola=-3, fundo=("laboratorio-frente", None), cara="aflito", falas=[("batida", "Tem cuidado, BIT.")])),
    (0.33, so(robo("batida", "abre", None, humor="ri"), "busto", 0.60, -12, fundo=("laboratorio-frente", None), cara="contente",
              falas=[("batida", "O próximo é o BROTO, o jardineiro. Parece fofinho, mas faz crescer tijolos novos.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R05-A", "RONDA 5", "BROTO", "estufa", "estufa", parte="antes")
pag((0.28, vista(fundo=("estufa-geral", None), leg=[("Estufa Suspensa. Uma ilha no céu, cheia de flores.", "be")])),
    (0.27, fn("girassol", fundo=("estufa-frente", None), cara={"broto": "contente"}, falas=[("broto", "Olá, BIT! Trouxe-te um girassol. Dá sorte… ao adversário.")])),
    (0.22, so(robo("bit", "peito", "cair", humor="curioso"), "busto", 0.36, 14, fundo=("estufa-tras", None), cara="surpreso", falas=[("bit", "Obrigado… acho eu.")])),
    (0.23, so(robo("broto", "abre", "abre", humor="calmo"), "busto", 0.60, -10, fundo=("estufa-frente", None), cara="calmo",
              falas=[("broto", "Trato das muralhas como das plantas: com paciência. E elas crescem sempre.")])))
cap("T1-R05-D", "RONDA 5", "BROTO", "estufa", "estufa", parte="depois")
pag((0.36, fn("floresce", fundo=("estufa-frente", None), cara={"bit": "aflito", "broto": "contente"}, efeito="flores", som=[("PLOP! PLOP!", 0.74, 0.17, 112, 6, "verde")],
              falas=[("bit", "Parto um, nascem dois!", {"em": (0.24, 0.14)})])),
    (0.27, so(robo("bit", "mira", "ampara", arma=1.0, humor="inclina", pes="luta"), "busto", 0.36, 36, rola=-4, fundo=("estufa-tras", None), cara="decidido",
              falas=[("bit", "Então é partir mais depressa do que crescem!")])),
    (0.37, fn("abre_muralha", "broto", 1, fundo=("estufa-frente", None), cara={"bit": "decidido", "broto": "surpreso"}, efeito="tiro_golo", som=[("GOLO!", 0.30, 0.84, 150, 5, "ouro")])))
pag((0.50, par(robo("bit", "cair", "cair", humor="firme"), robo("broto", "abre", "cair", humor="calmo"), "meio", giro=40, sep=1.6, fundo=("estufa-lado", None), cara={"bit": "contente", "broto": "contente"},
              falas=[("broto", "Cortaste-me as flores todas. Mas com cuidado. Gosto disso.")])),
    (0.50, so(robo("broto", "dedo", "cair", humor="inclina"), "busto", 0.62, -12, fundo=("estufa-frente", None), cara="aflito",
              falas=[("broto", "O GANCHO é o próximo. Aquela âncora puxa tudo o que apanha. Não te deixes arrastar.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-I02", "INTERLÚDIO", "ENTRETANTO", "posto", "posto", tam=112)
pag((0.32, vista(fundo=("posto-eclipse-noite-1", (0.14, 0.0, 0.90, 1.0)), efeito="neve", leg=[("Posto Eclipse, nessa noite.", "be")])),
    (0.33, so(robo("magnus", "peito", "punhos", humor="abatido"), "meio", 0.36, 22, fundo=("posto-eclipse-noite-3", (0.04, 0.0, 0.96, 1.0)), efeito="neve",
              falas=[("magnus", "O estudante passou o BROTO, mestre. Cinco vitórias seguidas.", {"tipo": "rubro"})])),
    (0.35, so(robo("eclipse", "cair", None, humor="firme", tira=()), "busto", 0.62, -14, el=-8, fundo=("posto-eclipse-noite-2", (0.30, 0.0, 1.0, 0.92)), efeito="neve", foco="roxo",
              falas=[("eclipse", "Um robô de série. Sem ultimate, sem patrocinador. E a multidão adora-o.", S)])))
pag((0.28, so(robo("magnus", "punho", "punhos", humor="inclina"), "busto", 0.36, 20, rola=-3, fundo=("posto-eclipse-noite-3", (0.04, 0.0, 0.96, 1.0)), efeito="neve",
              falas=[("magnus", "Quer que trate dele na arena?", {"tipo": "rubro"})])),
    (0.42, fn("chip_eclipse", fundo=("posto-eclipse-noite-2", (0.30, 0.0, 1.0, 0.92)), efeito="neve",
              falas=[("eclipse", "Na arena, não. Na oficina.", S), ("eclipse", "Põe um dos nossos chips no canhão dele. Que avarie à frente de toda a gente.", S)])),
    (0.30, fn("magnus_ajoelha", fundo=("posto-eclipse-noite-3", (0.04, 0.0, 0.96, 1.0)), efeito="neve", falas=[("magnus", "Às suas ordens, mestre.", {"tipo": "rubro"})])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R06-A", "RONDA 6", "GANCHO", "recife", "recife", parte="antes")
pag((0.27, vista(fundo=("recife-geral", None), leg=[("Recife dos Ganchos. Cheira a sal e a ferrugem.", "be")])),
    (0.28, so(robo("gancho", "ergue", "anca", humor="orgulho", pes="aberto"), "meio", 0.62, -10, el=-10, fundo=("recife-frente", None),
              falas=[("gancho", "Alto lá! Sou o capitão GANCHO, o terror dos sete mares!", G)])),
    (0.21, so(robo("bit", "queixo", "cair", humor="curioso"), "busto", 0.36, 16, fundo=("recife-tras", None), cara="calmo", falas=[("bit", "Capitão? E o barco?")])),
    (0.24, 0.52, so(robo("gancho", "nuca", "cair", humor="abatido"), "busto", 0.5, -8, fundo=("recife-frente", None), falas=[("gancho", "…Ainda ando a juntar para ele. E tu?")]),
     so(robo("bit", "abre", "cair", humor="calmo"), "busto", 0.5, 10, fundo=("recife-tras", None), cara="contente", falas=[("bit", "Propinas.")])))
cap("T1-R06-D", "RONDA 6", "GANCHO", "recife", "recife", parte="depois")
pag((0.38, fn("ancora", fundo=("recife-frente", None), cara={"bit": "assustado"}, efeito="corrente", som=[("ARRR!", 0.78, 0.15, 140, 6, "fogo")],
              falas=[("bit", "A minha muralha!", {**G, "em": (0.22, 0.14)})])),
    (0.26, so(robo("bit", "mira", "punhos", arma=1.0, humor="inclina", pes="luta"), "busto", 0.36, 30, rola=5, fundo=("recife-tras", None), cara="decidido",
              falas=[("bit", "Se a âncora está aqui… lá atrás não está ninguém.")])),
    (0.36, fn("abre_muralha", "gancho", 2, fundo=("recife-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.70, 0.84, 150, -6, "ouro")])))
pag((0.32, so(robo("gancho", "peito", "cair", humor="abatido"), "meio", 0.62, -12, fundo=("recife-frente", None), falas=[("gancho", "Levaste o tesouro, marinheiro. É justo.")])),
    (0.35, par(robo("bit", "cair", "cair", humor="inclina"), robo("gancho", "convida", "cair", humor="inclina"), "busto", giro=60, sep=1.05, fundo=("recife-lado", None), cara={"bit": "serio"},
              falas=[("gancho", "Conselho de pirata: há ratos no porão desta Taça. Vi gente do ECLIPSE a rondar as oficinas, de noite.")])),
    (0.33, so(robo("gancho", "aponta_lado", "anca", humor="orgulho"), "busto", 0.62, -8, rola=3, fundo=("recife-frente", None),
              falas=[("gancho", "A próxima é a ÓRBITA. Faz chover meteoros em meio campo. Ataca pelos lados!")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R07-A", "RONDA 7", "ÓRBITA", "observatorio", "observatorio", parte="antes")
pag((0.28, vista(fundo=("observatorio-geral", None), leg=[("Observatório Lunar. Aqui em cima, tudo é número.", "be")])),
    (0.28, so(robo("orbita", "dedo", "anca", humor="calmo"), "meio", 0.62, -12, fundo=("observatorio-frente", None),
              falas=[("orbita", "Calculei a tua trajetória, BIT. Probabilidade de vitória: três por cento.")])),
    (0.22, so(robo("bit", "abre", "cair", humor="calmo"), "busto", 0.36, 16, fundo=("observatorio-tras", None), cara="calmo",
              falas=[("bit", "Eu também faço contas. Falta-te uma variável.")])),
    (0.22, 0.54, so(robo("orbita", "queixo", "cair", humor="curioso"), "busto", 0.5, -8, fundo=("observatorio-frente", None), falas=[("orbita", "Impossível. Qual?")]),
     so(robo("bit", "punho", "cair", humor="orgulho"), "cara", 0.5, 8, fundo=("observatorio-tras", None), cara="decidido", falas=[("bit", "Eu.")])))
cap("T1-R07-D", "RONDA 7", "ÓRBITA", "observatorio", "observatorio", parte="depois")
pag((0.38, fn("meteoros", fundo=("observatorio-frente", None), cara={"bit": "aflito"}, efeito="meteoros", som=[("CABRUUM!", 0.72, 0.84, 122, -5, "roxo")],
              falas=[("bit", "Metade do campo… Então vou pela outra!", {"em": (0.26, 0.13)})])),
    (0.25, so(robo("bit", "mira", "punhos", arma=1.0, humor="inclina", pes="corre"), "busto", 0.38, 50, rola=-6, fundo=("observatorio-lado2", None), efeito="corrida", cara="decidido",
              falas=[("bit", "Dois ressaltos. Trinta e sete graus.")])),
    (0.37, fn("abre_muralha", "orbita", 0, fundo=("observatorio-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.70, 0.84, 150, -6, "ouro")])))
pag((0.29, so(robo("orbita", "queixo", "cair", humor="curioso"), "busto", 0.62, -10, fundo=("observatorio-frente", None), falas=[("orbita", "Erro de cálculo. Fascinante.")])),
    (0.38, so(robo("orbita", "mostra", "cair", humor="inclina"), "meio", 0.64, -14, fundo=("observatorio-frente", None), efeito="grafico",
              falas=[("orbita", "Tenho outra anomalia. Os pilotos avariados perderam a energia no mesmo segundo do combate. Não é acaso.")])),
    (0.33, so(robo("orbita", "dedo", "cair", humor="calmo"), "busto", 0.60, -8, rola=-3, fundo=("observatorio-frente", None),
              falas=[("orbita", "A seguir: a FAÍSCA, na Torre da Tempestade. Os raios caem onde menos esperas.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-I03", "INTERLÚDIO", "A PROVA", "dia", "treino", tam=128)
pag((0.38, so(robo("bit", "mira", "ampara", arma=1.0, humor="recua", pes="luta"), "meio", 0.42, 36, sobe=0.08, fundo=("circuito-aurora-dia-1", None), cara="surpreso", efeito="engasgo",
              leg=[("Circuito Aurora, na manhã seguinte.", "be")], som=[("PFFT…", 0.80, 0.30, 116, 8, "aco")])),
    (0.30, so(robo("bit", "mostra", "ampara", arma=1.0, humor="curioso"), "busto", 0.38, 14, fundo=("circuito-aurora-dia-2", None), cara="aflito",
              falas=[("bit", "Ontem estava perfeito. Calibrei-o eu.")])),
    (0.32, par(robo("bit", "oferece", "cair", humor="calmo"), robo("batida", "oferece", None, humor="inclina"), "meio", giro=52, sep=1.35, fundo=("circuito-aurora-dia-2", None), cara={"bit": "aflito", "batida": "serio"},
              falas=[("batida", "Deixa-me ver. Abre o braço.")])))
pag((0.35, fn("chip_mao", fundo=("circuito-aurora-dia-3", None), cara={"batida": "serio"}, falas=[("batida", "BIT… isto não é teu. Um chip colado ao cabo de energia. Desliga o canhão a meio do combate.")])),
    (0.31, fn("chip_perto", foco="roxo", falas=[("bit", "Tem uma marca. Um círculo negro com um aro de luz.", {"sem_cauda": 1})])),
    (0.34, so(robo("batida", "queixo", None, humor="inclina"), "cara", 0.62, -12, rola=3, fundo=("circuito-aurora-dia-3", None), cara="severo",
              falas=[("batida", "Um eclipse. É igual aos que tirei a três pilotos.")])))
pag((0.33, so(robo("bit", "punho", "punhos", humor="inclina"), "busto", 0.38, 12, el=-6, fundo=("circuito-aurora-dia-2", None), cara="zangado", foco="rubro",
              falas=[("bit", "Então é verdade. O ECLIPSE anda a sabotar a Taça. E agora quer sabotar-me a mim.")])),
    (0.32, so(robo("batida", "stop", None, humor="inclina"), "busto", 0.62, -14, fundo=("circuito-aurora-dia-3", None), cara="serio",
              falas=[("batida", "Se o acusares sem mais provas, ele diz que o chip é teu. E o expulso és tu.")])),
    (0.35, fn("chip_punho", fundo=("circuito-aurora-dia-2", None), cara={"bit": "decidido"},
              falas=[("bit", "Então guardo-o e continuo a ganhar. Quanto mais longe eu for, mais perto ele vai ter de chegar.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R08-A", "RONDA 8", "FAÍSCA", "tempestade", "tempestade", parte="antes")
pag((0.28, vista(fundo=("tempestade-geral", None), efeito="relampago_longe", leg=[("Torre da Tempestade. Cento e cinco metros de ferro, e o céu a rosnar.", "be")])),
    (0.28, so(robo("faisca", "dedo", "punhos", humor="firme"), "meio", 0.62, -10, el=-8, fundo=("tempestade-frente", None), efeito="relampago", som=[("CRAAAC!", 0.20, 0.72, 104, -10, "ciano")],
              falas=[("faisca", "Ouves? Um… dois… três.")])),
    (0.21, so(robo("bit", "cabeca", "cabeca", humor="recua"), "busto", 0.38, 12, rola=5, fundo=("tempestade-tras", None), cara="assustado", falas=[("bit", "Sinto os circuitos todos a tremer.")])),
    (0.23, so(robo("faisca", "cruza", "cruza", humor="calmo"), "busto", 0.60, -10, fundo=("tempestade-frente", None), falas=[("faisca", "Bom sinal. Quer dizer que estás vivo.")])))
cap("T1-R08-D", "RONDA 8", "FAÍSCA", "tempestade", "tempestade", parte="depois")
pag((0.38, fn("trovoada", fundo=("tempestade-frente", None), cara={"bit": "aflito"}, efeito="trovoada", som=[("CRAAAC!", 0.76, 0.84, 128, -6, "ciano")],
              falas=[("bit", "Não se vê nada… Mas ouve-se.", {"em": (0.26, 0.13)})])),
    (0.26, so(robo("bit", "mira", "ampara", arma=1.0, humor="firme"), "cara", 0.42, 18, fundo=("tempestade-tras", None), cara="fechado", falas=[("bit", "Um… dois…")])),
    (0.36, fn("abre_muralha", "faisca", 1, fundo=("tempestade-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", falas=[("bit", "Três!", {**G, "em": (0.20, 0.14)})], som=[("GOLO!", 0.30, 0.84, 150, 5, "ouro")])))
pag((0.32, so(robo("faisca", "peito", "punhos", humor="abatido"), "meio", 0.62, -12, fundo=("tempestade-frente", None),
              falas=[("faisca", "Contaste a trovoada. Tens mais voltagem do que parece.")])),
    (0.36, so(robo("faisca", "dedo", "cair", humor="inclina"), "busto", 0.62, -10, rola=3, fundo=("tempestade-frente", None),
              falas=[("faisca", "Ouve. O próximo é o MAGNUS, o braço armado do ECLIPSE. Anda a dizer que tem ordens para te tirar da Taça.")])),
    (0.32, so(robo("bit", "punho", "punhos", humor="firme"), "busto", 0.38, 14, el=-6, fundo=("tempestade-tras", None), cara="decidido", foco="ciano",
              falas=[("bit", "Que tente. Desta vez estou à espera dele.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R09-A", "RONDA 9", "MAGNUS", "posto5", "posto_05", parte="antes")
pag((0.28, vista(fundo=("posto_05-geral", None), leg=[("Posto Eclipse V. Hoje, a bancada está em silêncio.", "be")])),
    (0.28, so(robo("magnus", "punho", "punhos", humor="orgulho", pes="aberto"), "meio", 0.60, -12, el=-10, fundo=("posto_05-frente", None),
              falas=[("magnus", "O mestre ECLIPSE mandou-me acabar com a tua aventura, estudante.", {"tipo": "rubro"})])),
    (0.22, so(robo("bit", "aponta", "punhos", humor="inclina"), "busto", 0.36, 16, fundo=("posto_05-tras", None), cara="zangado",
              falas=[("bit", "Como acabaste com os pilotos que foram parar à enfermaria?")])),
    (0.22, so(robo("magnus", "cabeca", "punhos", humor="abatido"), "cara", 0.60, -8, rola=-4, fundo=("posto_05-frente", None),
              falas=[("magnus", "…Não sei do que falas. Bazuca pronta.", {"tipo": "rubro"})])))
cap("T1-R09-D", "RONDA 9", "MAGNUS", "posto5", "posto_05", parte="depois")
pag((0.38, fn("bazuca", fundo=("posto_05-frente", None), cara={"bit": "assustado"}, efeito="foguete", som=[("BUUUM!", 0.30, 0.18, 170, -8, "fogo")])),
    (0.27, so(robo("bit", "ampara", "punhos", humor="inclina", pes="joelho"), "busto", 0.38, 22, rola=-4, fundo=("posto_05-tras", None), efeito="fumo_atras", cara="surpreso",
              falas=[("bit", "Há ouro… por baixo da tinta preta?")])),
    (0.35, fn("abre_muralha", "magnus", 2, fundo=("posto_05-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.72, 0.84, 150, -5, "ouro")])))
pag((0.27, so(robo("magnus", "ampara", "punhos", humor="abatido", pes="joelho"), "busto", 0.62, -12, fundo=("posto_05-frente", None),
              falas=[("magnus", "Impossível… Um robô comum…", {"tipo": "rubro"})])),
    (0.33, fn("chip_mostra", "magnus", fundo=("posto_05-lado", None), cara={"bit": "decidido"},
              falas=[("bit", "Comum, mas com isto no bolso. Tem o símbolo do teu mestre. Estava no meu canhão.")])),
    (0.40, 0.52, so(robo("magnus", "punhos", "punhos", humor="inclina"), "busto", 0.5, -8, rola=4, fundo=("posto_05-frente", None),
              falas=[("magnus", "Não prova nada. O HÉLIO esmaga-te antes de lá chegares.", {"tipo": "rubro"})]),
     so(robo("batida", "peito", None, humor="inclina"), "cara", 0.5, 6, fundo=("circuito-aurora-dia-3", None), luz="dia", cara="aflito",
              falas=[("batida", "BIT, o HÉLIO é o campeão. A COROA SOLAR varre a arena inteira.", {"tipo": "tele"})])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R10-A", "RONDA 10", "HÉLIO", "coroa", "coroa", parte="antes")
pag((0.27, vista(fundo=("coroa-geral", None), leg=[("Coroa Solar, no topo da Torre do Sol. O campeão espera.", "be")])),
    (0.31, so(robo("helio", "cair", None, humor="orgulho"), "meio", 0.60, -10, el=-16, fundo=("coroa-frente", None), foco="ouro",
              falas=[("helio", "Então és tu o BIT de quem todos falam. Mostra-me o que vales, pequeno.")])),
    (0.20, so(robo("bit", "punho", "punhos", humor="firme"), "busto", 0.36, 14, el=8, fundo=("coroa-tras", None), cara="decidido", falas=[("bit", "Estou pronto, campeão.")])),
    (0.22, so(robo("helio", "mira", None, arma=1.0, humor="firme"), "cara", 0.62, -12, rola=3, fundo=("coroa-frente", None), falas=[("helio", "Ninguém está pronto para o sol.")])))
cap("T1-R10-P", "RONDA 10", "HÉLIO", "coroa", "coroa", parte="derrota")
pag((0.40, fn("raio_solar", fundo=("coroa-frente", None), cara={"bit": "assustado"}, efeito="raio_solar", som=[("VRAAAAM!", 0.34, 0.84, 140, -4, "ouro")])),
    (0.28, so(robo("bit", "ampara", "cabeca", humor="abatido", pes="sentado"), "busto", 0.42, 18, rola=5, fundo=("coroa-tras", None), efeito="fumo_atras", cara="triste",
              falas=[("bit", "Nem um tijolo ficou de pé…")])),
    (0.32, so(robo("helio", "abre", None, humor="inclina"), "busto", 0.62, -14, fundo=("coroa-frente", None),
              falas=[("helio", "…Não foi justo. Tu não tens ultimate, e eu usei a minha. Mas vi como lutaste com tão pouco.")])))
cap("T1-R10-V", "RONDA 10", "HÉLIO", "coroa", "coroa", parte="vitoria")
pag((0.36, fn("abre_muralha", "helio", 1, fundo=("coroa-frente", None), cara={"bit": "decidido"}, efeito="tiro_golo", som=[("GOLO!", 0.30, 0.84, 150, 5, "ouro")])),
    (0.32, so(robo("helio", "peito", None, humor="calmo"), "busto", 0.62, -12, fundo=("coroa-frente", None), falas=[("helio", "Venceste-me, e sem ultimate… Notável.")])),
    (0.32, so(robo("helio", "abre", None, humor="inclina"), "busto", 0.62, -16, rola=3, fundo=("coroa-frente", None), falas=[("helio", "Mas contra o ECLIPSE não vai chegar.")])))
cap("T1-R10-L", "RONDA 10", "O RAIO DE ELITE", "coroa", "coroa", tam=96, parte="licao")
pag((0.34, fn("chip_mostra", "helio", fundo=("coroa-lado", None), cara={"bit": "serio"}, falas=[("bit", "HÉLIO, antes de mais nada, olha para isto. Estava no meu canhão.")])),
    (0.33, so(robo("helio", "queixo", None, humor="abatido"), "busto", 0.62, -12, fundo=("coroa-frente", None),
              falas=[("helio", "Um chip do eclipse. Vi este desenho nos destroços de três pilotos. Nunca o consegui provar.")])),
    (0.33, so(robo("helio", "punho", None, humor="firme"), "busto", 0.60, -10, el=-6, fundo=("coroa-frente", None),
              falas=[("helio", "Agora temos uma prova. Mas ele só cai se o venceres à frente da cidade inteira, na final.")])))
pag((0.32, par(robo("bit", "cair", "cair", humor="firme"), robo("helio", "convida", None, humor="inclina"), "meio", giro=46, sep=1.45, fundo=("coroa-lado", None), cara={"bit": "surpreso"}, foco=None,
              falas=[("helio", "Vou ensinar-te o meu raio solar. Mais pequeno do que o meu… mas é teu.")])),
    (0.42, fn("elite_nasce", fundo=("coroa-frente", None), foco="ouro", cara={"elite": "decidido"}, efeito="aura", som=[("RAIO DE ELITE!", 0.50, 0.86, 138, -4, "ouro")])),
    (0.26, so(robo("helio", "dedo", None, humor="calmo"), "busto", 0.62, -12, fundo=("coroa-frente", None),
              falas=[("helio", "Usa-o quando a escuridão dele se abrir. É aí que a luz entra.")])))
pag((0.46, so(robo("batida", "cabeca", None, humor="recua"), "busto", 0.62, -14, fundo=("coroa-lado", None), cara="surpreso", falas=[("batida", "BIT… Estás a brilhar. Literalmente.")])),
    (0.54, so(robo("elite", "punho", "anca", humor="orgulho"), "meio", 0.44, 12, el=-10, fundo=("coroa-frente", None), foco="ouro", cara="decidido",
              falas=[("elite", "Pela enfermaria. Pelos pilotos que ele sabotou."), ("elite", "E pelas propinas.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-R11-A", "A FINAL", "ECLIPSE", "santuario", "santuario", parte="antes")
pag((0.27, vista(fundo=("santuario-geral", None), falas=[("voltz", "A grande final! O estudante que ninguém esperava… contra o invicto ECLIPSE!", VOZ(1.02, 0.95))])),
    (0.29, so(robo("eclipse", "cair", None, humor="orgulho"), "meio", 0.60, -12, el=-14, fundo=("santuario-frente", None), foco="roxo",
              falas=[("eclipse", "Então o robô de série chegou à final. Com um brilho emprestado.", S)])),
    (0.22, so(robo("elite", "aponta", "punhos", humor="inclina"), "busto", 0.36, 18, fundo=("santuario-tras", None), cara="zangado",
              falas=[("elite", "Sabotaste pilotos e compraste dirigentes. Hoje acaba, ECLIPSE.")])),
    (0.22, so(robo("eclipse", "mira", None, arma=1.0, humor="firme"), "busto", 0.62, -14, rola=4, fundo=("santuario-frente", None),
              falas=[("eclipse", "Provas não ganham finais. A minha singularidade engole tudo. Até a tua luz.", S)])))
cap("T1-R11-D", "A FINAL", "ECLIPSE", "santuario", "santuario", parte="depois")
pag((0.40, fn("singularidade", fundo=("santuario-frente", None), cara={"elite": "aflito"}, efeito="singularidade", som=[("VUUUUUM", 0.66, 0.85, 130, -5, "roxo")],
              falas=[("elite", "Está a puxar tudo!", {**G, "em": (0.22, 0.14)})])),
    (0.24, so(robo("elite", "mira", "ampara", arma=1.0, humor="inclina"), "cara", 0.42, 24, rola=-4, fundo=("santuario-tras", None), cara="fechado",
              falas=[("elite", "Quando a escuridão se abrir… é aí que a luz entra.")])),
    (0.36, fn("raio_elite", fundo=("santuario-frente", None), cara={"elite": "decidido"}, efeito="raio_elite", som=[("RAIO DE ELITE!", 0.50, 0.86, 130, -4, "ouro")])))
pag((0.30, so(robo("eclipse", "ampara", None, humor="abatido", pes="joelho", tira=("vazio", "orbita")), "busto", 0.62, -12, rola=-5, fundo=("santuario-frente", None),
              falas=[("eclipse", "Não… Vencida… por um estudante?", S)])),
    (0.38, fn("descontrolo", fundo=("santuario-frente", None), efeito="descontrolo", leg=[("Sem dono, a singularidade começa a crescer.", "ce")],
              falas=[("voltz", "Atenção, público! Afastem-se da arena!", VOZ(1.0, 0.5))])),
    (0.32, so(robo("helio", "stop", None, humor="inclina"), "meio", 0.44, 16, el=-12, rola=-6, fundo=("santuario-lado", None), foco="ouro",
              falas=[("helio", "Para trás, todos! Eu seguro-a!", G)])))
pag((0.52, fn("engole", fundo=("santuario-frente", None), efeito="engole", leg=[("O HÉLIO abre a coroa solar e engole a escuridão de uma vez.", "ce"), ("Por um instante, o sol dele fica negro.", "bd")])),
    (0.48, so(robo("helio", "peito", None, humor="abatido"), "busto", 0.60, -8, fundo=("santuario-frente", None), falas=[("helio", "Está contida. Ninguém se magoou.")])))

# ---------------------------------------------------------------------------------------------------------------------
cap("T1-E01", "EPÍLOGO", "O CAMPEÃO", "estadio", "estadio", tam=120)
pag((0.46, fn("taca_ao_alto", fundo=("estadio-noite-2", None), cara={"elite": "contente"}, efeito="confetes", foco="ouro",
              falas=[("voltz", "O BIT DE ELITE vence a Taça Charge Arena!", VOZ(1.02, 0.6))])),
    (0.27, fn("expulsos", luz="vulto", fundo=("estadio-noite-3", (0.30, 0.0, 1.0, 1.0)),
              leg=[("Com o chip e os dados da ÓRBITA, o Conselho das Arenas expulsa o ECLIPSE e o MAGNUS da Liga.", "ce")])),
    (0.27, so(robo("batida", "punho", None, humor="ri"), "busto", 0.66, -14, fundo=("estadio-noite-2", None), efeito="confetes", cara="contente",
              falas=[("batida", "CAMPEÃO! O prémio paga o curso… e chega para a enfermaria não fechar?")])))
pag((0.34, par(robo("elite", "convida", "cair", humor="calmo"), robo("batida", "peito", None, humor="ri"), "meio", giro=50, sep=1.35, fundo=("estadio-noite-2", None), efeito="confetes", cara={"elite": "contente", "batida": "surpreso"},
              falas=[("elite", "Chega para as duas coisas. Fica com a tua parte, BATIDA.")])),
    (0.28, so(robo("helio", "peito", None, humor="calmo"), "busto", 0.60, -10, fundo=("estadio-noite-2", None), falas=[("helio", "Bem feito, BIT. A arena está limpa outra vez.")])),
    (0.38, fn("devagar", luz="poente", fundo=("universidade-dia-2", (0.25, 0.0, 0.75, 1.0)), cara={"bit": "contente", "agente": "contente"}, falas=[("bit", "E desta vez… vou devagar.")])))
cap("T1-E02", "EPÍLOGO", "MAIS TARDE", "noite_torre", "coroa", tam=120)
pag((0.30, vista(fundo=("coroa-geral", None), efeito="anoitece", leg=[("Nessa noite, no alto da Torre do Sol, o HÉLIO está sozinho.", "be")])),
    (0.36, so(robo("helio", "peito", None, humor="abatido"), "meio", 0.58, -10, fundo=("coroa-lado", None), efeito="anoitece",
              falas=[("helio", "Está contida. Eu consigo contê-la. Ninguém precisa de saber.")])),
    (0.34, fn("sol_negro", fundo=("coroa-lado", None), efeito="sol_negro", leg=[("No peito do campeão, por um instante, a luz pisca… negra.", "ce"), ("Fim da primeira temporada.", "bd")])))


def quadros(chave):
    """(nome, painel, página, posição) de cada quadro do capítulo, por ordem."""
    for n, pagina in enumerate(CAPS[chave]["paginas"], 1):
        k = 0
        for _, _, ps in pagina:
            for q in ps:
                k += 1
                yield f"P{n:02d}Q{k:02d}", q, n, k


if __name__ == "__main__":
    import sys
    tudo = 0
    for c in (sys.argv[1:] or CAPS):
        nomes = [n for n, *_ in quadros(c)]
        tudo += len(nomes)
        print(c, len(CAPS[c]["paginas"]), "folhas", len(nomes), "quadros")
    print(tudo)
