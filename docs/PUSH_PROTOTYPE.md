# Mecânicas compartilhadas de contato

A cena jogável do antigo laboratório foi removida. Empurrão, pegada e quedas continuam como componentes da [travessia](STREET_CROSSING.md). Os testes isolados instanciam `push_arena.gd` diretamente; os valores abaixo documentam esse perfil base de teste, enquanto a travessia configura seu próprio perfil.

Não há esquiva, rolamento, deslize, arremesso nem munição na base de contato. Caminhada, aceleração, frenagem, controle aéreo, sprint (8,5 m/s), salto e animações direcionais seguem a base da Índia. `ground_motion.gd` compartilha a integração física com a Índia, preservando seus valores. O agachamento usa cápsula individual e verifica espaço para levantar. Perder foco pausa a simulação e as animações dos personagens.

## Empurrão

O empurrão é uma interferência leve para uma futura corrida. Preparação de 0,28 s, recuperação de 0,32 s e intervalo de 2 s entre tentativas, inclusive ao errar. No instante de contato, a arena consulta o registro `actors` e seleciona o adversário mais próximo dentro de 1,30 m entre origens, no cone frontal estreito (produto escalar mínimo 0,90; aproximadamente 26 graus de cada lado), com diferença de altura de até 0,90 m e caminho livre. Paredes e outros corpos bloqueiam o contato. Cada tentativa acerta no máximo um participante; direção fica fixada ao iniciar a ação. Girar a câmera durante a preparação não redireciona o empurrão.

Esses tempos e esse cone permanecem como padrão da base dos testes. A travessia tem um perfil mais rápido e tolerante, documentado em [STREET_CROSSING.md](STREET_CROSSING.md), com a mesma força de impacto.

O alvo preserva 75% da velocidade horizontal e recebe um acréscimo de 2,6 m/s na direção do contato. Continua podendo dirigir o movimento: durante 0,18 s, sua velocidade desejada fica em 70%, voltando ao normal em seguida. A integração normal de movimento dissipa o pequeno impulso; não há lançamento, giro forçado para encarar o atacante nem bloqueio do controle. Uma proteção de 1,4 s evita empurrões consecutivos imediatos. Ser atingido cancela um empurrão ainda não liberado. Quem empurra também tem custo: mantém o sprint, mas sua velocidade desejada fica em 80% durante a ação. A física controla o deslocamento, sem root motion aplicado ao corpo.

### Gesto procedural

Cada empurrão válido tem 20% de chance de derrubar um alvo no chão. Ajustar `knockdown_chance` (0–1) na arena; o RNG é exclusivo da mecânica. A maioria dos acertos continua usando a reação leve. A queda dura 0,9 s, 1,05 s ou 1,2 s, com queda e recuperação a partir de clipes existentes, sem dano ou impulso maior. Durante a queda, movimento voluntário, salto e empurrão ficam bloqueados, a cápsula baixa e a física continua respeitando o cenário. Ao levantar, resta pelo menos 0,8 s de proteção contra novos empurrões. Reset cancela a queda e restaura a cápsula; pausa congela a sequência. Não é ragdoll. As suítes forçam os casos 0% e 100%, e usam uma semente fixa para verificar que 20% produz ambos os resultados.

`push_pose.gd` é um `SkeletonModifier3D` por personagem, aplicado depois das animações compartilhadas de locomoção. Mantém pernas e quadril intactos, inclina o tronco e resolve os dois braços com segmentos de comprimento fixo e pontos de contato separados no tronco. A mão abre para o contato. O alcance fica limitado a 96% da soma dos segmentos e o destino não pode passar para trás do ombro. A preparação aumenta suavemente o peso da pose até o instante de liberação; a recuperação devolve braço e tronco à locomoção atual. O alvo recebe uma inclinação curta na direção do impulso, mantendo a corrida.

### Quedas com animações existentes

A queda rígida que girava o quadril foi removida. `push_fall_animations.gd` prepara duas sequências compartilhadas uma única vez, usando o esqueleto e os clipes originais:

- Contato pela frente: `Death 01` → `Lay To Idle`, queda para trás e recuperação com apoio do braço.
- Contato pelas costas: `Death 02` → `Crawl Exit`, queda para frente e recuperação da posição deitada de barriga para baixo.

Os nomes `Death` pertencem ao pack; não causam morte ou eliminação neste protótipo. A direção é escolhida pelo produto escalar entre a frente visual do alvo e a direção do empurrão. A sequência reserva 0,34 s para cair, 0,08 s para unir as poses e 0,48 s para levantar, formando a sequência base de 0,9 s e preservando a proteção após levantar. As transições entram com crossfade e retornam à locomoção. O modificador procedural mantém as poses articuladas do clipe e acrescenta somente o alinhamento direcional descrito abaixo. A translação horizontal da raiz/quadril é normalizada para que a animação não acrescente deslocamento ao impulso físico. Não há ragdoll, reconstrução de clipes durante a partida ou mudança no modelo/base de animações da Índia.

Uma correção direcional no quadril alinha o eixo real do clipe (+Z para frente, -Z para trás) ao vetor mundial do impulso, incluindo laterais e diagonais. O peso entra durante os primeiros 0,18 s e desaparece entre 0,66 e 0,9 s, devolvendo a orientação ao levantar. A câmera e a orientação de controle não giram; a correção não move a raiz nem altera o impulso físico. A direção fica fixada no instante do acerto e reset/recuperação limpam o ajuste. A suíte visual mede o vetor cabeça–quadril após o modificador, exigindo alinhamento com o impulso em cinco direções e duas orientações da vítima.

`vary_knockdown_time` na arena ativa por padrão uma variação pequena por queda: 0, 0,15 ou 0,30 s extras no chão, com chances iguais. O total fica entre 0,9 e 1,2 s. Esse sorteio usa `recovery_rng`, separado do sorteio de derrubar. São seis clipes compartilhados (duas direções × três durações), preparados somente na criação da biblioteca. A pausa acontece na pose caída antes da transição para levantar; a velocidade dos movimentos de queda e recuperação não muda. O alinhamento direcional usa o mesmo relógio de pose e permanece fixo durante a pausa. A proteção é calculada pelo total sorteado mais 0,8 s, e reset limpa a variação por instância. Desativar a opção mantém sempre a duração base de 0,9 s.

`tools/preview_push_falls.gd` gera uma folha de contato local em `tests/push-fall-clips.png` para comparar poses dos clipes originais. Os testes visuais capturam as duas quedas e suas recuperações; os testes de regras verificam direção, raiz sem deslocamento adicional, bloqueio de ações, pausa/reset e proteção ao levantar.

A arena fornece um alvo visual próximo no início e confirma ou limpa esse alvo ao resolver o contato físico. Antes do contato, a mão acompanha a superfície próxima do tronco; quando não há alvo, o gesto se estende para o espaço livre e recolhe. A busca visual pode alcançar 30 cm além do alcance físico, mas não concede acerto. Não há encaixe garantido da palma em toda distância: o limite anatômico prevalece. Referência fraca evita reter personagens removidos. Pausa congela o modificador junto com o personagem; reset e interrupção limpam a pose. Nenhuma textura, malha ou biblioteca é recriada durante a ação.

`team_size` aceita 1–3, padrão 1. Existe um jogador local; os demais são bots. `is_player` indica controle local e `team_id` aliança. Aliados colidem, mas não podem empurrar uns aos outros. Não existem regras de fim de rodada nesses testes isolados. Bots se aproximam do adversário mais próximo e alternam tentativas de empurrar e agarrar a curta distância; navegação ao redor de obstáculos fica fora deste primeiro protótipo.

## Organização e validação

### Agarrar

Os valores desta seção são da base dos testes isolados. A cena de travessia usa um perfil próprio mais responsivo, com aproximação assistida e puxão físico, documentado em [STREET_CROSSING.md](STREET_CROSSING.md).

Botão direito inicia uma tentativa de pegada de duas mãos. Exige chão, postura em pé, 0,78 m entre origens, cone frontal (produto escalar 0,88), caminho livre e preparação de 0,18 s. Uma tentativa só acontece ao pressionar: manter o botão não repete automaticamente após falhar ou esgotar o tempo. Tentativas têm intervalo de 3 s, inclusive se errarem. Não se pode agarrar durante empurrão, reação, queda ou outra pegada. Uma vítima pode ter somente um agarrador, e aliados não se agarram.

A pegada dura no máximo 1,8 s. Segurar reduz a velocidade desejada do agarrador para 60% e da vítima para 35%, sem sprint, salto ou novo agachamento. Os dois ainda podem dirigir o movimento. Não há joint, teletransporte, arraste forçado, dano, arremesso nem chance de queda causada por agarrar. As mãos acompanham o tronco, com dedos parcialmente fechados e limites anatômicos; pernas seguem a locomoção. A pose recolhe em 0,16 s após a soltura.

O contato das mãos usa o centro da palma (entre punho e base do indicador), em vez de mirar somente o punho. Dois pontos de apoio no tronco são calculados a partir dos ossos dos ombros e de uma seção elíptica ajustada ao modelo compartilhado, acompanhando frente, costas, laterais e a locomoção da vítima. O modificador alinha os ombros do agarrador e ajusta sua inclinação em duas etapas limitadas para alcançar esses pontos, preservando o comprimento dos braços e compensando a inclinação da cabeça. O limite físico próximo de 0,78 m evita uma pegada ativa com as mãos no ar. Os bots se aproximam até essa distância antes de tentar agarrar. A verificação visual mede a distância real das duas palmas aos apoios após o modificador, com tolerância de 2,5 cm na pose inicial e 3,5 cm durante movimento e variação de orientação; também verifica que os braços mantêm seu comprimento original.

O vínculo oferece resistência gradual ao afastamento entre 0,72 e 0,78 m. O componente limita somente a parte da velocidade atual e desejada que afasta cada participante do parceiro; aproximação, movimento lateral e gravidade continuam livres. A aplicação passa por `move_and_slide`, sem reposicionar ou puxar os corpos. Isso impede escapar facilmente apenas caminhando para trás, mantendo os limites de alcance das mãos e a soltura por impacto, obstáculo ou botão.

Soltar o botão, encontrar um obstáculo ou receber um empurrão em qualquer participante encerra o contato imediatamente. Virar a câmera já não rompe a pegada. Separação acima de 1,05 m, diferença de altura acima de 0,65 m ou perda do chão rompem o contato somente se persistirem por 0,12 s. Pausa/perda de foco, reset e remoção de participante também limpam o vínculo. A vítima recebe 1,1 s de proteção contra outra pegada. A proteção contra empurrões/quedas também impede iniciar uma pegada, preservando a recuperação dessas ações. Bots alternam entre empurrar e tentar agarrar, usando as mesmas regras. A base dos testes permanece sem fim de rodada; a arena mantém o registro de participantes e resolve o contato.

`grab_action.gd` é um componente por personagem: executa preparação, vínculo exclusivo, temporizadores e soltura. `push_arena.gd` seleciona o alvo ao resolver o contato; `push_actor.gd` aplica as restrições de movimento e `push_pose.gd` apresenta o gesto. Sinais tipados `contact_requested`, `hold_started` e `hold_ended` expõem os eventos sem barramento global.

- `push_arena.gd`: registro, entrada, pausa, reset e resolução do alvo.
- `push_actor.gd`: execução de movimento, empurrão e reação.
- `grab_action.gd`: execução da pegada curta e limpeza dos dois participantes.
- `push_pose.gd`: camada procedural de tronco, dois braços e reação leve, sem alterar física ou selecionar acertos.
- `push_fall_animations.gd`: composição inicial e compartilhada das duas sequências de queda/recuperação.
- `push_bot.gd`: decisões de aproximação e tentativa.
- `push_camera.gd`: câmera e colisão com cenário.
- `push_scenery.gd`: piso, limites e dois obstáculos neutros.
- `push_hud.gd`: ajuda inicial/pausa e mira, usando o tema compartilhado. Sem painéis permanentes de combate.

Executar `./tools/run_tests.ps1 -Tests push,push_visual`. A primeira suíte verifica deslocamento real, alcance/cone, obstrução, colisão contra parede, proteção/recuperação, interrupção, pausa/reset, bot e equipes 3v3. A segunda usa renderização para verificar ajuda, estados de animação, movimento/sprint/agachamento/salto e redimensionamento. Capturas `tests/push-*.png` e `.png.import` ficam locais e ignoradas pelo Git.

Executar também `./tools/run_tests.ps1 -Tests grab,grab_visual`. A suíte de regras usa 3v3 e verifica vínculo real, exclusividade, redução observável do movimento, cancelamento, soltura manual/automática, cooldown/proteção, distância, olhar, obstáculos, impactos nos dois participantes, pausa/reset, aliados e remoção da vítima. A suíte visual verifica entrada real do botão direito, duas mãos, recolhimento, movimento conjunto sem sprint, ajuda e janela menor.







