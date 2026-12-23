extends RefCounted
## O que cada robô diz ao lançar a ultimate (scripts/ui/ultimate_card.gd). Curtas: leem-se num segundo. Quem tem duas alterna.

const LINES := {
	0: ["É só geometria.", "Contas feitas. Agora é a sério!"],                    # BIT
	1: ["Fogo à vontade!", "Nunca falhei uma missão."],                           # SALVO
	2: ["As estrelas obedecem-me.", "Está escrito no céu."],                      # ÓRBITA
	3: ["Da raiz à vitória!", "Isto vai dar flor!"],                              # BROTO
	4: ["Ninguém me dobra!", "Bate à vontade. Eu aguento."],                      # BIGORNA
	5: ["O teu sol acaba aqui.", "Ajoelha-te perante a escuridão."],              # ECLIPSE
	6: ["Sai da frente, novato!", "Fui eu que fiz. Não falha."],                  # ROSCA
	7: ["Pisca, e já perdeste.", "Eu chego antes do trovão."],                    # FAÍSCA
	8: ["A dose certa de energia!", "Confia na doutora."],                        # BATIDA
	9: ["Esse tesouro é meu!", "Chamem-me capitão!"],                             # GANCHO
	10: ["A luz vence sempre.", "Eu sou o sol desta arena."],                     # HÉLIO
	11: ["Nada fica de pé.", "Sou a tua última memória."],                        # MAGNUS
	12: ["Alvo marcado. Fim da conversa."],                                       # SALVO BLINDADO
	13: ["Eu engulo estrelas."],                                                  # ÓRBITA DOURADA
	14: ["A selva vai engolir-te."],                                              # BROTO SELVAGEM
	15: ["Fui feito no fogo."],                                                   # BIGORNA DE FORJA
	16: ["Eu sou o fim."],                                                        # ECLIPSE RUBRO
	17: ["As minhas máquinas não perdoam."],                                      # ROSCA TURBO
	18: ["Eu sou a tempestade."],                                                 # FAÍSCA TEMPESTADE
	19: ["Vai doer. Só a ti."],                                                   # BATIDA NEON
	20: ["Nem os mortos me escapam."],                                            # GANCHO NEGRO
	21: ["O teu dia acabou."],                                                    # HÉLIO POENTE
	22: ["Treinei para este momento.", "Já não sou aprendiz."],                   # BIT DE ELITE
	23: ["Curva-te perante o imperador."]}                                        # MAGNUS IMPERADOR

static func of(skin: int, turn: int = 0) -> String:
	var all: Array = LINES.get(skin, [])
	return String(all[turn % all.size()]) if not all.is_empty() else ""
