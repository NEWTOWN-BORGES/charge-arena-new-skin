# Modo História em BD manga: plano e decisões (para continuar noutra sessão)

## Decisões tuas (dezembro de 2026)
- **Só leitura:** o modo História passa a uma BD digital em estilo manga, para ler e acompanhar, sem combates jogáveis. Os outros modos do jogo não mudam.
- **De raiz e no meu estilo:** a BD faz-se do zero, num estilo manga definido por mim. Não se usam as 40 vinhetas nem o leitor de BD do Codex. O resto do trabalho do Codex fica no jogo: os fillers, as relíquias, as missões dos bairros e o mapa de Voltara.
- **Ilustrações por IA, com o plugin CellCog.** Sem 3D na História:
  - nada de modelos, renders, retratos (`art/story/faces`) nem cenários renderizados (`art/story/scenes`);
  - nada de imagens geradas por cima de 3D;
  - nada de desenho vetorial.
- **O guião é a fonte:** `scripts/story/story_script.gd`.
  - Mantêm-se a ordem, os acontecimentos, as falas, as personalidades e os desfechos.
  - As falas viram balões curtos em PT-PT, com o mesmo sentido.
  - Não se inventa enredo.
- **Combates em sequência de BD:** onde estão todos, o movimento, o impacto e a consequência.
- **A partir do SALVO (ronda 2):** encurtar as batalhas. Apontar para uma ou duas páginas de ação, com os momentos decisivos e sem repetir planos. Manter as falas do guião e separar a derrota da história principal.
- **Derrotas:** finais alternativos ilustrados, como páginas extra no mapa. A história segue pela vitória.
- **Missões da cidade:** também passam a BD, e ler o episódio desbloqueia a relíquia (a caderneta e a Platina passam a contar a leitura).
- **Quantidade:** muitos quadros, quantos o guião e as falas pedirem.

## Desenho
- **Primeiro, as fichas:** antes dos quadros, uma ficha de personagem por robô, gerada no estilo escolhido e aprovada por ti. Mostra a silhueta, as proporções, as cores, as armas, as marcas e as luzes. Segue-se a ficha em todos os quadros.
- **Traço:** manga a tinta, expressões naturais e ação com peso. Nada infantil, sem poses repetidas e sem efeitos exagerados.
- **Diálogos e emoção:** nos diálogos, alterna-se quem fala com a reação de quem ouve. Nos robôs, a emoção vê-se na postura, na cabeça, nas mãos e nas luzes.
- **Leitura no telemóvel:** painéis grandes, de leitura vertical, com balões legíveis e caudas para quem fala. Os grandes planos ficam para as revelações, as reações e os momentos decisivos.

## Entregas
- **Cada quadro:**
  - ID `T1-C01-P01-Q03` (temporada, capítulo, página, quadro);
  - capítulo, cena, personagens e desfecho (oficial ou derrota);
  - o desenho limpo e a versão com balões.
- **As falas:** ficam à parte, em `scripts/story/comic/<capítulo>.json`, com a fala original ao lado para rever. Os balões vão para `localization/translations.csv`.
- **Cenas em falta:** ficam assinaladas, sem 3D e sem o robô errado.
- **Aprovação:** mostro-te as páginas antes de integrar ou gerar APKs.

## Ordem de trabalho
1. **Pôr o CellCog a funcionar:** tu instalas o plugin, eu confirmo as ferramentas numa sessão nova e faço um teste de consistência com 3 quadros.
2. **Fichas de personagem do piloto:** o BIT, o AGENTE e a BATIDA, para aprovares.
3. **O piloto:**
   - o Capítulo 1, «A MULTA» (`INTRO`, desde o cartão do capítulo até «…sem dinheiro para o semestre»);
   - a luta de treino com a BATIDA no Circuito Aurora: as regras (falas 83 a 87), a luta em sequência, `TRAINING_WON` e `TRAINING_AFTER`;
   - o final alternativo `TRAINING_LOST`, com «Voltar ao mapa».

   Quadros numerados, páginas limpas e com balões, e o ficheiro das falas. Envio para aprovares.
4. **O leitor no jogo (depois da aprovação):**
   - a História só de leitura, para todos;
   - painéis verticais e balões desenhados pelo Godot por cima do desenho limpo;
   - as derrotas como extras no mapa e as missões em BD.
5. **Produção por capítulos:** a Temporada 1, a Temporada 2, os seis fillers e as missões dos bairros. Cada capítulo é aprovado antes de integrar.

## Notas
- **A mota voadora:** pediste-a para o BIT no Capítulo 1. O guião diz «desligue os propulsores», o que serve para a mota. Confirmar no piloto.
- **O estilo BD dos outros modos** (Opções › Imagem › «Estilo BD (teste)») é outro trabalho, já no jogo, e não toca na História.
