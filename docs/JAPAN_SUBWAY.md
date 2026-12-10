# Japan Subway — protótipo independente

Cena: `scenes/japan_subway.tscn`. Abrir na Godot 4.7.2 e pressionar **F6**. F5 continua abrindo a Índia; não é necessário mudar `project.godot`.

Os assets novos permanecem locais, fora do commit. Para executar o spray em outra instalação, disponibilizar o pack `free-smoke-vfx-godot-4_v1.0.2` em `assets/`, mantendo sua estrutura original. O código depende de `project/addons/pyrolux_fx/core/pyrolux_meshes.gd` e `project/addons/pyrolux_fx/shaders/pyrolux_puff.gdshader` dentro desse pack. Nenhum objeto LFS é enviado com este minigame.

Disputa de fotos de expressões engraçadas entre personagens adultos vestidos. O vagão aberto em corte mantém a composição e a paleta azul-esverdeada do protótipo, com bancos estofados segmentados, bordas suavizadas, divisórias e apoios de braço. Portas e janelas têm molduras, borrachas, frisos e vidros estilizados; barras cilíndricas, alças redondas, bagageiros, luminárias e um mapa gráfico completam o interior. As portas duplas de embarque são intercaladas com bancos nas paredes laterais. Um banco curto separa o primeiro acesso da extremidade do vagão; o banco principal preserva os seis lugares da partida. Os acessos têm vidros altos arredondados, frisos amarelos, puxadores e áreas de segurança amarelas no piso. Divisórias moldadas com apoios metálicos, grelhas sob os bancos e painéis gráficos sobre as janelas seguem a referência fotográfica fornecida, mantendo a paleta estilizada. Na extremidade há uma porta estreita individual de passagem entre vagões. Piso, paredes laterais, bancos, janelas, portas e apoios continuam à frente até além do enquadramento, sem uma borda transversal visível que sugira o fim do trem. A parede oposta à câmera tem altura completa; somente a parede próxima é cortada acima do encosto. `subway_camera.gd` comunica o lado da vista ao cenário ao enquadrar o jogador, sem reconstruir malhas por frame. Corrimãos superiores, alças e bagageiros seguem pelo comprimento dos bancos em ambos os lados, com apoios também na extremidade frontal. O teto permanece aberto. As aparências existentes são temporárias. Não há conteúdo íntimo, áudio novo, rede ou sistema de pausa.

As peças do interior são geradas na Godot, sem depender de um pack externo. `subway_interior_mesh.gd` prepara malhas de bordas suavizadas, reutilizadas por dimensão; `subway_scenery.gd` monta o cenário e compartilha materiais e malhas entre suas peças. Não há reconstrução por frame. O teste de proporção reduz a largura de 7,8 para 5,8 unidades: cada lateral e seus bancos se aproximam 1 unidade do eixo. As vagas passam de X = ±3,18 para ±2,18, preservando posições longitudinais, alturas e dimensões dos assentos, escala dos personagens e largura da porta central. O corredor colorido passa de 4,8 para 2,8 unidades. Molduras e luminárias da extremidade são ajustadas ao novo espaço e os bagageiros sobem para preservar a leitura da vista oposta. A câmera e as regras permanecem iguais; a posição atual do passageiro é preservada.

A iluminação voltou à configuração uniforme de luz ambiente e uma luz direcional. O fundo permanece em `#101820`; os vidros são estáticos, sem túnel em movimento nem luzes pulsantes. Os testes de iluminação localizada foram removidos.

## Jogar

- Pressionar **Ready** na ajuda inicial.
- Segurar botão esquerdo do mouse ou **Space** para levantar o celular. Manter por 1,5 s enquanto o passageiro usa o próprio telefone conclui uma foto.
- Soltar para abaixar. Uma captura incompleta é cancelada. Cada foto concluída exige soltar o botão antes da próxima.
- A distração dura entre 2,2 e 4,8 s, sorteados novamente a cada ciclo e no replay. Isso permite oportunidades curtas para uma foto e longas para arriscar mais. Todos compartilham a mesma janela. O aviso de levantar a cabeça dura de 0,25 a 0,4 s, sorteado a cada distração, ainda dentro da fase segura. A animação ajusta a velocidade ao tempo efetivamente restante, nunca ampliando a janela por causa da apresentação. Depois guarda o aparelho e verifica as três direções, com giro de 0,85 s e observação de 1,5 s em cada uma.
- Tentar fotografar durante qualquer parte da varredura causa flagrante imediato, mesmo fora da direção observada. Não há captura congelada nem estado de espera pelo telefone. A entrada local resolve uma tentativa inválida no próprio evento, antes do próximo passo de física. Continuar uma captura quando o passageiro guarda o telefone também causa flagrante.
- O primeiro flagrante elimina o participante pelo restante da rodada: cancela a captura, abaixa o aparelho e bloqueia novas tentativas, mesmo quando o passageiro volta ao telefone. As fotos já concluídas ficam congeladas para o resultado, mas um participante eliminado perde a disputa individual.
- A rodada dura 45 s por padrão, sem meta ou limite de três fotos. Fotografar exige uma nova pressão/liberação a cada captura. O relógio compacto mostra o tempo restante; somente fotos concluídas até o limite contam. Uma foto segura concluída exatamente no limite vale; uma incompleta é cancelada.
- A rodada termina quando o tempo acaba ou todos foram pegos. Em competição, vence quem tiver mais fotos entre os participantes não eliminados; pontuações máximas iguais empatam. Sozinho, ser pego encerra imediatamente; sobrevivendo até o limite, o resultado mostra a quantidade de fotos.
- Com outros participantes, ser pego bloqueia apenas o jogador local, que acompanha o restante da rodada. **Play again** ou **R** inicia uma nova rodada e restaura todos os participantes. Perder o foco da janela solta o aparelho, mas não pausa a partida.

A almofada azul identifica o participante local. Os seis participantes ficam sentados, três por banco lateral, e o passageiro observado permanece em pé no corredor. Não há bloqueio entre participantes, deslocamento livre ou sabotagem. A ajuda aparece antes da rodada; durante o jogo há um relógio compacto, progresso de captura e contagem local contextuais, sem placar permanente. Após um flagrante local, o aviso de eliminação e a contagem congelada permanecem até o resultado.

As seis vagas escolhem poses de um conjunto de dez clipes: `Sitting Idle`, `Sitting Idle 02`, `Sitting Idle 03`, `Sitting Nodding`, `Sitting Talking` e `Anrico Sitting 02`, `03`, `04`, `07` e `10`. A primeira distribuição destaca as poses Anrico, incluindo pernas cruzadas, pernas afastadas e diferentes gestos de braços. A cada replay/R, a distribuição avança três posições nesse conjunto, sem repetir uma pose entre os participantes da mesma rodada. A mudança é exclusivamente visual; os lugares e regras permanecem iguais. A altura do quadril é alinhada à almofada ao selecionar a pose. Captura, reação e comemoração preservam quadril e pernas. Os clipes são preparados uma vez e compartilhados; modelo, esqueleto, UVs e as animações da Índia ficam preservados. Transições de sentar/levantar, poses no chão e poses que dependem de poltrona/copo não entram no conjunto de bancos.

O celular usa poses próprias, sem `Pistol Idle`. `subway_phone_animation.gd` calcula dois braços dobrados, mãos nas bordas e dedos em torno de um aparelho vertical, gravando o resultado em keyframes de uma biblioteca compartilhada. Essa preparação ocorre somente na criação da biblioteca; não há IK por frame. Há clipes de levantar (0,22 s), segurar e abaixar (0,18 s), sobre as dez bases sentadas e a base em pé do passageiro. A montagem na mão direita compensa os eixos do rig, mantendo a tela voltada ao usuário do aparelho e a câmera traseira para fora. O tronco dos participantes gira suavemente em direção ao passageiro ao fotografar, sem mover quadril ou pernas. O flagrante esconde o aparelho imediatamente e mantém a reação existente.

Ao fotografar, os participantes estendem os braços em direção ao alvo, com pequena flexão nos cotovelos. A posição de leitura do passageiro permanece mais próxima do corpo. O teste visual verifica folga de pelo menos 30 cm entre o osso da cabeça e o centro do aparelho, medida no eixo da câmera traseira nas seis poses de captura, e produz uma vista lateral para inspeção da distância.

## Animação do passageiro

O passageiro usa quatro perfis de leitura: aparelho mais alto e afastado, aparelho baixo com cabeça inclinada para a tela, leitura lateral e leitura baixa em outra postura de descanso. Os clipes usam bases em pé (`Idle`, `Idle Fold Arms` e `Idle Look Around`), com altura, alcance e inclinação de tela distintos. A direção da cabeça é preparada nos keyframes para acompanhar a tela. Não há IK por frame nem modificação do modelo/esqueleto/UVs.

`subway_passenger_visual.gd` alterna os perfis a cada 1,2–1,8 s enquanto o passageiro usa o aparelho, com transições suaves. Um conjunto embaralhado usa todos os quatro antes de repetir e evita repetições consecutivas, inclusive na troca de conjunto. A variação para no aviso de fim da distração, quando a cabeça se levanta; o celular desaparece imediatamente ao começar a varredura. O temporizador visual e seu gerador aleatório são independentes das fases, duração das janelas, regras de flagrante e decisões dos bots.

## Giros e observação sem celular

O passageiro usa `Turn 90 Left`, `Turn 90 Right`, `Turn180 Left Root Motion` e `Turn180 Right Root Motion` para virar com passos e transferência de peso. A preparação remove a rotação acumulada do quadril e descarta trilhas de transformação de nós de cena. A orientação do personagem segue a curva de giro extraída do clipe, ajustada ao ângulo real e aos 0,85 s da fase existente. Assim o movimento não soma duas rotações nem desloca permanentemente a origem da partida. As versões de 180 graus atendem giros maiores; os olhares normais usam as de 90 graus.

Ao chegar à direção observada, alterna `Idle`, `Idle Fold Arms`, `Idle Look Around` e `Idle No`, sem repetir a variante anterior. Ao voltar à leitura, as trilhas de quadril/pernas do giro são sobrepostas à animação de uso do telefone, preservando a pegada das mãos. O ator de apresentação conduz os movimentos; a arena apenas comunica a fase e a direção. Clipes, curvas e mapeamentos de trilhas são preparados uma vez e compartilhados, sem gerar recursos por frame. Os tempos de distração/aviso/observação e as regras de flagrante não mudam.

## Spray de pimenta no flagrante

Ao ser pego, o participante continua eliminado imediatamente pelas mesmas regras. O passageiro se orienta para o infrator, levanta um frasco vermelho e dispara um jato cartunesco com gotículas e névoa no rosto. O bico é um marcador preso ao frasco da mão direita; o destino acompanha o osso da cabeça do personagem atingido durante a reação. O efeito não cria colisores, projéteis de combate, dano adicional, som ou penalidade extra.

As reações simultâneas entram em fila, sem repetir um participante na mesma rodada; o jogador local tem prioridade entre as próximas reações. Os relógios e as regras continuam rodando. Enquanto a reação está ativa, ela tem prioridade visual; ao terminar, a apresentação retoma a fase atual, incluindo o aviso se ele ainda estiver em andamento. O spray pode concluir depois do resultado, mas replay cancela toda a fila e remove o jato antes de restaurar os participantes.

Ao terminar a emissão do spray, o atingido permanece sentado, com o tronco levemente reclinado e a cabeça inclinada para trás, como desmaiado. Mantém a expressão de derrota existente (`CharacterAppearance.impact_frame`) e esconde o celular até o replay. A pose é preparada uma vez para cada variante sentada, preservando pernas e quadril; não altera o modelo, o esqueleto compartilhado nem as regras da rodada. O replay restaura pose e expressão neutras.

O efeito reutiliza o shader procedural e as malhas de quads do pack MIT `assets/free-smoke-vfx-godot-4_v1.0.2`, preservado sem alterações. A fumaça recebe tom âmbar, emissão curta horizontal e uma nuvem no rosto, com dissipação após o disparo. Não existe cone sólido. Shader, malhas e animação são compartilhados; os dois materiais e os estados de direção são por instância. O movimento das nuvens acontece no shader, sem atualização individual de partículas na CPU ou geração de texturas. O include exigido pelo shader original e suas licenças ficam em `addons/pyrolux_fx`; consulte seu `README_INTEGRATION.md`. Nenhum plugin ou preset global é ativado.

## Quantidade e equipes

No nó raiz da cena, o Inspector expõe:

- `participant_count`: 1–6, padrão 6.
- `local_slot`: índice do jogador local, 0–5, limitado às vagas ocupadas.
- `team_size`: 1–3, padrão 1 (competição individual).
- `round_duration`: duração da rodada em segundos, padrão 45. O relógio só começa depois de **Ready**.
- `bot_seed`: semente reproduzível das decisões dos bots.
- `distraction_min` / `distraction_max`: limites da distração, padrão 2,2–4,8 s. O limite inferior efetivo é 2,2 s para preservar uma oportunidade de captura.
- `distraction_seed`: 0 (padrão) sorteia uma sequência a cada abertura; outro valor reproduz uma sequência específica, independentemente das poses e dos bots. Replay continua a sequência, sem repetir sempre o mesmo início. As suítes usam semente explícita.

Há um jogador local e bots nas outras vagas, todos ao redor do mesmo passageiro. Os pares de marcas só indicam a direção observada; não são duplas nem setores isolados. Cinco participantes compartilham a mesma disputa, sem adversário exclusivo para quem ocupar a quinta posição.

`actors` contém todos os participantes; `is_player` identifica entrada/câmera local e `team_id` identifica aliança. `living_actors(team)` consulta quem não foi eliminado. A eliminação local não encerra uma partida com aliados vivos. Em equipes, as fotos válidas já obtidas pelos membros ficam acumuladas; a equipe só continua elegível enquanto ao menos um integrante não foi pego. A classificação usa fotos por integrante inicial, equivalente a somar fotos em 3v3, para comparar grupos incompletos. Equipes totalmente eliminadas perdem independentemente das fotos acumuladas. Empates dividem a melhor colocação. O resultado local continua indicando **CAUGHT!** se o próprio jogador foi pego, mesmo quando aliados vencem.

A câmera é ortográfica inclinada, com enquadramento conforme o lado local. É uma visualização local da mesma simulação, sem tela dividida e sem multiplayer de rede.

## Organização

Scripts específicos em `scripts/minigames/japan_subway/`:

- `subway_match.gd`: composição, registro, entrada e regras da rodada.
- `subway_participant.gd`: execução de captura, cancelamento e eliminação permanente até a próxima rodada.
- `subway_passenger.gd`: ciclo público de atenção com três fases, sorteio da duração da distração e aviso anterior à fase insegura.
- `subway_bot.gd`: decisões por pistas atuais, atraso e erros ocasionais; não consulta o próximo alvo ou o tempo restante do passageiro.
- `subway_character.gd`: apresentação do modelo, aparência, celular e reações visuais; seleciona clipes sem preparar keyframes.
- `subway_animation_library.gd`: preparação única e cache da biblioteca compartilhada de clipes; compõe ações sentadas e reúne os geradores específicos de animação.
- `subway_phone_animation.gd`: preparação dos keyframes próprios de segurar, levantar e abaixar o aparelho, usando o rig existente.
- `subway_passenger_animation.gd`: preparação dos quatro perfis de leitura e suas transições.
- `subway_passenger_visual.gd`: alternância visual de poses, sem acesso ao relógio ou às decisões da partida.
- `subway_passenger_turn.gd`: normalização dos clipes Turn, curvas de orientação e sobreposição de pernas durante o retorno à leitura.
- `subway_pepper_animation.gd`: keyframes próprios para apontar o frasco com o rig existente.
- `subway_pepper_spray.gd`: fila e sequência visual das reações aos participantes eliminados.
- `subway_spray_burst.gd`: configuração da fumaça PYROLUX entre o bico e o rosto, sem regras de combate.
- `subway_scenery.gd`: estrutura neutra e ambiente/iluminação exclusivos.
- `subway_camera.gd`: enquadramento local.
- `subway_hud.gd`: ajuda inicial, relógio atualizado por sinal somente quando muda o segundo exibido, captura contextual, estado eliminado e resultado.

Não instancia `actor.gd`, projéteis, IA de combate ou HUD da Índia. Reutiliza o GLB original, clipes compatíveis, `CharacterAppearance`, shader facial e tema `sports_theme.gd`, sem alterar seus consumidores atuais. Não instancia o pátio, céu, névoa, poeira ou decoração da Índia. Novas aparências devem fornecer skin, base facial limpa e atlas coordenado por recurso, preservando modelo/esqueleto/UVs.

## Verificação

```powershell
./tools/run_tests.ps1 -Tests subway,subway_visual
./tools/run_tests.ps1 -Tests smoke,teams,faces,ui
```

`subway.gd` também verifica o lado correto da câmera nos seis assentos, flagrantes mesmo quando um avanço grande atravessa toda a fase perigosa e fotos efetivamente concluídas antes da transição. A arena subdivide avanços nos limites de fase e conclusão de captura; uma tentativa no limite inseguro continua sendo flagrante. As consultas de existência de participantes vivos encerram no primeiro encontrado, sem alocar listas a cada frame.

`subway.gd` cobre fotos reais sem limite de três, liberação obrigatória, flagrante permanente, impossibilidade de repetir após ser pego, pontuação congelada, janelas sorteadas e aviso, registros de 1–6 participantes (incluindo cinco), fotos no limite exato do relógio, captura incompleta no fim, resultado por pontuação, empates, equipes com aliados sobreviventes ou totalmente eliminadas, bots fotografando durante uma rodada cronometrada, fim antecipado com todos pegos e replay.

`subway_visual.gd` exige renderização. Verifica entrada combinada, perda de foco, aparelho visível, seis participantes fotografando sentados com variações, ajuda, captura, antecipação, flagrante, resultado, replay e enquadramento de cinco participantes pelo lado oposto em janela menor. Verifica também orientação vertical do aparelho, câmera traseira apontando para o passageiro, distância das duas mãos ao telefone e retorno após abaixar, incluindo uma captura aproximada da pegada. A suíte de regras verifica movimento real da mão ao levantar, altura do quadril e pés fora dos bancos nas seis ações das dez variações, além da redistribuição sem repetição no replay. A validação de giros mede deslocamento real dos pés, remoção da rotação duplicada do quadril, chegada à direção final sem mover a origem, idles sem repetição e retorno à leitura com sobreposição de pernas. Capturas próximas mostram início/meio/fim dos giros e as quatro poses sem celular. Capturas `tests/subway-*.png` são locais e ignoradas pelo Git, assim como seus `.png.import`. A suíte está registrada na lista de testes visuais do executor.

## Medição de desempenho

Executar a Godot com `--path . --script res://tools/benchmark_subway.gd`. O benchmark fixa poses, resolução de 1280×720, desliga VSync e mede 360 frames após 60 de aquecimento nas duas vistas. Não representa a carga máxima da partida. Na revisão local com GTX 650 Ti, a apresentação aprovada ficou próxima de 2 ms por frame. Um teste de agrupamento por MultiMesh reduziu chamadas de desenho de 1058 para 342 na vista inicial, mas aumentou o tempo médio de aproximadamente 2,06 para 2,37 ms; por isso foi descartado. O cenário mantém o compartilhamento de malhas/materiais por dimensão e as peças individuais, sem pooling ou novos efeitos visuais.
