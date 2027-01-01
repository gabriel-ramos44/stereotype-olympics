# Diretrizes de interface — Stereotype Olympics

## Direção aprovada: festival esportivo

O [plano de identidade visual](VISUAL_IDENTITY.md) registra a referência escolhida para a abertura. O menu principal combina estádio 3D, elenco animado e marca recortada. O foco usa triângulo creme e faixa coral escura `#C73528` com texto creme. Formulários aparecem após selecionar a ação. A prática reaproveita a mesma lista e Esc devolve o foco à escolha anterior.

Usar Nunito Black nos títulos e ações. Instruções, pausa e resultado não usam cartões creme.

A direção testada e aprovada na Índia passa a valer para todas as interfaces existentes. Substitui o acabamento Wii Sports / Frutiger Aero anterior. Preservar a economia de informação durante a partida e as regras específicas de cada modalidade.

## Linguagem visual

- Superfícies foscas creme `#FFF5E6`, texto azul profundo `#192C46`, ação coral `#FF6554`, detalhes teal (`#16877F` em texto, `#35C6BB` em indicadores) e amarelo `#FFD35A` em celebrações.
- Tipografia forte para títulos, textos auxiliares menores e legíveis, cantos suaves e sombras curtas. Sem vidro, brilho ou contornos celestes. Usar azul profundo nos botões para contraste.
- **Instruções:** `scripts/ui/match_briefing.gd`. Lateral azul-escura inclinada com objetivo, controles essenciais com ícones do Kenney, pontos, uma dica e `Ready`, ao lado de uma cena do minigame. Online, cada jogador aparece com a sua cor e um ✓ quando está pronto. Os textos ficam em `GAMES`; as cenas são geradas por `tools/bake_briefings.gd` em `assets/ui/briefings`. Sem elas, aparece a própria partida. Online, a lateral varre a tela do globo e recua para o lugar; o mapa é montado depois disso, com `Loading...` no lugar de `Ready`. Ao começar, a lateral atravessa a tela e revela a partida.
- **Pausa:** `scripts/ui/match_sidebar.gd`. Lateral azul-escura inclinada com as três cores do festival, título creme e a mesma lista do menu. O jogo fica desfocado ao lado; em salas online permanece nítido, porque a partida continua. Na prática do metrô e dos cangurus, `scripts/ui/practice_pause.gd` cuida do Esc.
- **Configurações:** `scripts/ui/settings_page.gd`, no menu principal e em toda pausa. A lateral acrescenta `Settings` antes da última opção. Volume, velocidade do mouse e tela cheia ficam em `scripts/settings.gd` e são salvos em `user://settings.cfg`. Toda câmera controlada pelo mouse multiplica o movimento por `Settings.mouse_speed`.
- **Resultado:** `scripts/ui/match_result.gd`. Letreiro com contorno sobre a cena final, letras que entram uma a uma e opções na base, que aparecem um instante depois. Amarelo e confete somente na vitória; os demais resultados usam creme.
- **Pontos do minigame:** `scripts/ui/match_points.gd`. Faixas inclinadas com a cor de cada jogador, da última colocação para a primeira; a do jogador local é mais larga.
- **Ranking:** `scripts/ui/championship_ranking.gd`. Lateral da pausa sobre o lobby, com pontos ganhos e total. A câmera recua para mostrar todo o elenco. Na última partida, o título mostra o campeão em amarelo.
- Online, letreiro, pontos e ranking avançam sozinhos, sem botões. `Leave Room` e `Return to Lobby` ficam no Esc.
- **Indicadores da partida:** `scripts/ui/hud_ink.gd`. Sem painel de fundo: ícones e números em cores fortes com contorno azul-escuro, no estilo do letreiro do resultado. Coral para vida, teal para barras, amarelo para colocação e avisos, creme para números e `#4A5C74` para o que está vazio. O relógio mostra só os números, que ficam coral e pulsam nos últimos 10 segundos.
- Preservar espaço livre para a ação. Não adicionar um painel ou rótulo quando um símbolo contextual basta. Não acrescentar menus ou mecânicas a protótipos sem solicitação.
- Reutilizar `scripts/ui/sports_theme.gd`: `festival_theme()`/`make_theme()`, `festival_panel()`, `compact_panel()`, `heading()` e `backdrop()`. Os recursos são construídos ao criar a interface, não por frame.

## HUD da Índia

- Sem painel, a 24 px das bordas em 1280 × 720. Três corações locais na primeira linha e cinco ícones de munição, menores, na segunda. Os vazios continuam visíveis em azul-acinzentado. Com a munição zerada, o primeiro ícone se enche de baixo para cima até a recarga e dá um pulo quando ela chega, sem texto.
- Fita curva de força contextual, a 75% da escala original, abaixo dos pés do personagem. Progressão verde → amarelo → laranja → vermelho; desaparece suavemente ao soltar. Sem painel, porcentagem ou rótulo permanente.
- Sem previsão de trajetória, vida/munição inimiga, placares, título/local, comandos permanentes ou painel de esquiva. Mira discreta é permitida.
- Esc abre a pausa e oculta o HUD. A partida fica congelada; `Resume`/Esc retoma e `Restart` reinicia. Não disparar nem consumir munição ao retomar. Regras de pausa ficam na arena; HUD apresenta e encaminha ações.
- Resultado com `VICTORY!` ou `NICE TRY!`, a colocação, os pontos feitos e as opções `Play Again` e `Main Menu`. Não inventar estatísticas ou recompensas. HUD oculto no resultado. Quem é eliminado vê a própria queda por 1,6 s e depois acompanha quem o derrubou, sem corações nem munição na tela. Os cliques trocam de adversário, como nas facas. Online, o nome aparece embaixo em uma faixa inclinada na cor do jogador (`scripts/ui/watched_name.gd`).

## Metrô

- Bilhete creme com o relógio e o trenzinho. No canto oposto, um cartão arredondado por jogador, preenchido com a cor dele, com retrato, nome e fotos. O do jogador local tem borda creme e o de quem foi pego fica cinza. O resultado mantém as fotos obtidas e o replay.
- Quatro arcos delimitam o corpo inteiro do passageiro. Segmentos móveis diminuem até coincidir com as marcas fixas e ficam verdes na janela de soltura. Usar teal e creme com sombra azul profunda para contraste; sem círculo completo, barra de progresso ou instrução durante o foco.
- Após soltar, indicador persiste brevemente verde no acerto ou vermelho no erro, com fade e som correspondente. Não exibir legendas de acerto/erro ou contagens nesse feedback. Nova tentativa interrompe a resposta anterior sem bloqueio.
- Flagrante mostra o estado eliminado e a contagem congelada até o fim, sem novas tentativas. Contagens ficam no estado eliminado e no resultado. Não importar corações, munição ou medidor de arremesso.

## Travessia e playground de empurrões

- Ajuda somente antes da partida e na pausa. A alternância de bots fica na pausa. Preservar os comportamentos de pausa de cada arena.
- Travessia mantém câmera isométrica e não tem vida, munição, mira ou placar. Só quem a câmera segue tem o anel no chão: o corredor local e, depois da chegada, quem está sendo assistido (`refresh_marker`); área segura e chegada ficam no cenário. O relógio da Índia mostra o tempo restante. Ao cruzar, a colocação aparece brevemente (`1ST!`), o corredor espera na calçada e a câmera acompanha quem ainda corre. Os cliques trocam de corredor; online, aparece a faixa com o nome. A corrida termina com `FINISH!` quando todos cruzam ou `TIME'S UP!` após 3 minutos, com a colocação do jogador e a ação de replay.
- Playground mantém somente a mira discreta durante a ação. Não inventar resultado ou pontuação nesse sandbox.

## Facas

- Corações, fôlego da esquiva, relógio e quantidade de lutadores vivos. Sem placar permanente.
- Quem é eliminado vê a própria queda por 1,6 s e depois acompanha quem o derrubou. O clique esquerdo passa para o próximo lutador vivo e o direito volta ao anterior. Online, aparece somente o nome de quem está sendo assistido, na mesma faixa da Índia, sem indicar os botões do mouse.
- Resultado com a colocação e os pontos feitos.

## Canguru

- Primeira pessoa com mira discreta, colocação grande em amarelo no canto superior esquerdo, barra de progresso no topo e o relógio compartilhado no canto superior direito. Avisos curtos, como `CHECKPOINT`, aparecem abaixo da barra. Preservar a tela livre.
- Ao cruzar, a colocação aparece brevemente, o corredor espera no fundo da plataforma e a câmera acompanha quem lidera entre os que ainda correm. Os cliques trocam de corredor, e o escolhido fica na tela até cruzar; online, aparece a faixa com o nome. A corrida termina com `FINISH!` ou `TIME'S UP!`, após 3 minutos no Outback e 6 no Circuit. O resultado oferece `Race Again` e `Main Menu`.
## Interação, idioma e implementação

- Transições curtas (0,15–0,25 s), sem bloquear o jogo; sons discretos e pontuais.
- Margens seguras de pelo menos 24 px em 1280 × 720. Ancorar à borda ou centro e conferir redimensionamento e foco.
- HUD apresenta; arena/personagens mantêm regras e estado. Preferir sinais tipados. Não alterar combate, equipes, captura, tráfego ou movimento como parte do tema.
- Reutilizar packs Kenney locais quando adequados, preservando License.txt CC0. Controles nativos e desenho vetorial são adequados.
- Todo texto apresentado ao jogador deve ser escrito em inglês e passar por `tr()`. Não concatenar fragmentos traduzíveis. Não adicionar traduções ou seletor de idioma.

## Verificação

Conferir visualmente introdução, partida, pausa, vitória/derrota ou resultado disponível, estados contextuais, replay e redimensionamento. Usar `ui`, `subway_visual`, `street_visual` e `kangaroo_visual` conforme a interface alterada. Capturas e `.png.import` de teste ficam locais e não são versionados; versionar `.uid` de scripts.
