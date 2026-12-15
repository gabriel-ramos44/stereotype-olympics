# Diretrizes de interface — Stereotype Olympics

Direção aprovada: inspiração Wii Sports / Frutiger Aero, com identidade própria, transparência e informação mínima. Estas regras substituem a proposta anterior de placares, títulos e comandos permanentes.

## HUD de jogo
- Somente a vida do jogador local: três corações, no canto superior esquerdo, em uma cápsula pequena de vidro translúcido. Cada acerto retira um coração; vida do oponente permanece oculta.
- Medidor de força centralizado abaixo/atrás dos pés do personagem, acompanhando sua posição projetada e respeitando as margens da tela. Somente ao carregar o lançamento, desaparecendo suavemente ao soltar. Formato de fita curva: começo fino e ponta mais larga, inspirado na referência fornecida pelo usuário. Progressão verde → amarelo → laranja → vermelho; sem painel, porcentagem ou rótulo permanente.
- Não mostrar previsão de trajetória, pontos no mundo, placares, título/local, lista de controles, notificações repetitivas ou painel de esquiva durante a partida. Mira discreta é permitida.
- Ajuda contextual apenas quando necessária: por exemplo, cursor liberado. Resultado aparece ao fim da partida com ação clara para jogar novamente.

## Linguagem visual
- Vidro branco/azulado translúcido: cenário visível através das superfícies. Brilho superior suave, contornos azul-celeste finos, cantos arredondados e sombras discretas. Evitar grandes áreas brancas opacas.
- Paleta central: texto #23455C; azul #208FCA; bordas #8CC8E5. Corações em coral/rosa com contorno claro; vazios devem ter preenchimento reduzido e contorno legível.
- Preservar espaço livre para a ação. Não adicionar um painel ou rótulo quando um símbolo contextual basta. Evitar contornos pretos grossos e ornamentos chamativos.
- Transparência deve preservar legibilidade de texto e estados sobre áreas claras e escuras. Painéis de resultado podem ter mais opacidade que elementos decorativos.

## Interação e implementação
- Transições curtas (0,15–0,25 s), suaves, sem bloquear o jogo. Sons discretos e pontuais. Botões com normal, hover, pressionado e foco.
- Margens seguras de pelo menos 24 px em 1280 × 720. Ancorar à borda ou centro e verificar redimensionamento.
- Tema compartilhado: `scripts/ui/sports_theme.gd`. HUD: `scripts/ui/match_hud.gd`. Corações: `scripts/ui/player_hearts.gd`. Fita de força: `scripts/ui/power_ribbon.gd`.
- Reutilizar os packs locais Kenney UI Pack, Input Prompts e Interface Sounds quando necessários; preservar License.txt CC0. Controles nativos e desenho vetorial em Godot são adequados para elementos específicos do HUD.
- Estado de vida, força e combate pertence à arena/personagens; HUD só apresenta. Vida máxima atual: três acertos por participante. Nenhuma mecânica extra deve ser adicionada em tarefas visuais sem solicitação.

## Verificação
Inspecionar HUD ocioso (só corações), perda de vida, força em vários níveis, desaparecimento ao soltar, cursor liberado, vitória/derrota e replay. Confirmar ausência de vida inimiga e trajetória, contraste, transparência e limites após redimensionar. Teste com janela: `tests/ui.gd`.


## Idioma
Todos os textos apresentados no jogo devem estar em inglês. Strings de origem legíveis em inglês devem passar por `tr()` nos pontos de apresentação/definição, preparando a localização futura sem adicionar idiomas ou seletor agora. Não concatenar fragmentos de frases traduzíveis. Documentação interna pode permanecer em português.

## Rodada cronometrada do metrô

O minigame do metrô usa relógio compacto em vidro no topo central, sem placar permanente. Durante a tentativa, quatro arcos de enquadramento delimitam o corpo inteiro do passageiro. Os segmentos móveis diminuem até coincidir com as marcas fixas e ficam verdes, com brilho breve, na janela de soltura. Usar contornos finos azul-celeste e branco com sombra azul-escura discreta para contraste; sem círculos completos, barra de progresso ou painel de instrução durante o foco. A ajuda inicial explica o controle. Após soltar, o próprio indicador persiste brevemente verde no acerto ou vermelho no erro, com fade e o som local correspondente. Não exibir legendas de acerto/erro ou contagem durante esse feedback. Uma nova tentativa interrompe a resposta anterior sem bloqueio. As contagens permanecem no estado eliminado e no resultado. Um flagrante mostra o estado local eliminado e a contagem congelada até o fim, sem permitir novas tentativas. O resultado apresenta as fotos obtidas e replay. Não importar corações, munição ou medidor de arremesso para essa mecânica. O HUD apenas apresenta tempo e estado enviados pelas regras.

## Munição limitada
Com a mecânica de munição aprovada, o HUD também pode mostrar um indicador de cinco cocozinhos para a munição local, abaixo dos corações. Usar a mesma cápsula de vidro translúcido e brilho dos corações; ícones preenchidos mostram cargas disponíveis e contornos esmaecidos mostram cargas gastas. Com zero cargas, manter os cinco vazios e mostrar discretamente o tempo até a recuperação de emergência, em inglês. Não mostrar munição inimiga nem adicionar listas de comandos ou alertas permanentes. Coletas são indicadas pelos objetos no cenário, sem marcadores que ocupem o HUD.

## Protótipo de travessia

`street_crossing.tscn` usa câmera isométrica fixa e não tem vida ou munição. Mostrar ajuda somente antes da corrida/na pausa, e resultado com replay ao terminar, mantendo o tema de vidro compartilhado. Durante a travessia, não mostrar mira, placar ou lista de comandos. Anéis discretos no chão identificam os times; a área segura e a chegada são indicadas no próprio cenário. Conferir veículos/personagens visíveis, olhar à frente, resultado e redimensionamento na suíte `street_visual`.

