# Street Crossing — blockout de travessia

Abrir `scenes/street_crossing.tscn` na Godot e pressionar **F6**. A Índia continua como cena inicial. A cena do antigo laboratório foi removida; as mecânicas compartilhadas continuam cobertas por testes automatizados. Esta cena usa os mesmos personagens e ações em uma corrida de travessia local com bots, sem rede. Veículos usam os modelos GLB locais de `assets/vehicles/LowPolyJapaneseVehiclesFree`: compactos, kei cars, pequenas picapes e scooters, com três cores por modelo.

## Controles e câmera

- WASD: movimento contínuo relativo à tela, incluindo diagonais normalizadas.
- O personagem gira para a direção do movimento e mantém a última orientação ao parar. Empurrão/pegada usam essa orientação, sem mirar com o mouse.
- Shift: correr em qualquer direção; espaço: salto; Ctrl: agachar.
- Clique esquerdo: empurrar. Segurar direito: tentar agarrar; soltar: largar.
- R: reiniciar a corrida; Esc/perda de foco: pausar. **Ready** inicia/retoma; **Race again** reinicia depois do resultado.

A câmera é ortográfica, com ângulo elevado fixo e acompanhamento suave, mostrando mais espaço à frente na travessia. Movimento do mouse não gira a câmera. O cursor pode ficar visível. O HUD apresenta ajuda apenas antes da partida/na pausa e um resultado ao final, usando o tema compartilhado, sem corações, munição, mira, lista permanente de comandos ou placar. Anéis no chão identificam os times (azul/coral).

## Rua e regras do protótipo

O percurso padrão tem dois trechos de seis faixas horizontais, totalizando 47 m entre a largada (`z = 10`) e a chegada (`z = -37`), o dobro do percurso inicial. Cada trecho tem uma área segura central; uma calçada intermediária une os trechos em `z = -13.75`. Há quatro carros por faixa (24 por trecho), com velocidades base de cruzeiro de 7–11 m/s, mais 24 scooters por trecho nos quatro corredores internos, com cruzeiro base de 12–15 m/s. Cada metade da via tem três faixas no mesmo sentido, em fluxos opostos separados pela área segura central. Instâncias reutilizam as malhas e os materiais dos modelos e as formas de colisão de mesmas dimensões; esses recursos não são recriados durante o movimento. Veículos reaparecem somente fora da área visível lateral. Tráfego só avança enquanto a corrida está ativa.

O contato com um veículo cancela ações/pegadas e inicia uma queda na direção do impacto, com pequeno impulso físico e colisão com o cenário. A animação leva cerca de 0,4 s para cair e mantém o corpo no chão até o respawn: 1,2 s após o contato por padrão (`crash_duration`, ajustável entre 0,7–2 s). São usados clipes de queda existentes com orientação procedural, sem ragdoll de ossos. Durante a queda, comandos, pegadas e novos atropelamentos ficam bloqueados; os outros participantes continuam correndo. Depois, o personagem volta à sua vaga na calçada inicial com 1 s de proteção. Não causa dano, eliminação nem fim da rodada. Pausa congela a sequência; reiniciar cancela a queda; resultado congela o corpo e impede respawn tardio.

A verificação usa uma varredura relativa entre a posição anterior/atual do veículo e do personagem, incluindo altura; um avanço rápido não pode atravessar um participante sem detectar contato. Os limites da cápsula são tratados conservadoramente como uma caixa nessa varredura, portanto contatos nos cantos podem ocorrer um pouco antes do contato exato da cápsula. Veículos não transportam participantes como plataformas. Saltos acima da altura do veículo passam sem contato.

O primeiro participante que chega à calçada oposta (`z <= -37` no percurso padrão) vence para seu time. Chegadas dos dois times no mesmo passo resultam em empate. `team_size` aceita 1–3, padrão 1; todos largam na mesma calçada, em seis vagas sem sobreposição. `actors` e consultas por time são a fonte das regras. O jogador local ser atropelado não impede um aliado de vencer. Resultado congela personagens e tráfego; replay restaura a rodada. As proteções contra ações aliadas são preservadas.

Bots atravessam cada metade da via sem parar nos corredores de motos, usando posições, velocidades e manobras atuais dos veículos para esperar uma brecha na calçada/área central e manter o movimento durante a travessia. Não consultam sequências futuras de sorteio. Quando há um adversário próximo à frente, podem empurrar/agarrar pelas mesmas regras. É IA de blockout, sem navegação complexa nem otimização da melhor rota. Empurrão e pegada usam os perfis específicos da travessia descritos abaixo; a base dos testes isolados mantém seus valores anteriores.

## Ativação por trechos

`section_count = 2` é o padrão; 1 mantém o percurso de 23,5 m para testes isolados. `street_route.gd` concentra comprimento, chegada e etapas de travessia. A câmera mantém tamanho 15 e acompanha todo o percurso, sem afastar o enquadramento. Bots atravessam as quatro metades de via e usam a calçada intermediária como área segura. Atropelamentos continuam voltando à largada original, após a queda; não há checkpoint novo.

Existem 96 veículos pré-criados (48 por trecho), compartilhando malhas, materiais e colisores. Cada fluxo de três faixas e dois corredores, com 24 veículos, é ativado pela proximidade de qualquer participante do registro `actors`, incluindo adversários/bots fora da câmera. Também permanecem ativos os blocos visíveis na câmera, com margem para evitar surgimento nas bordas. Blocos distantes param a simulação/rodas e ficam invisíveis/sem colisão; sua geometria não é recriada ao reativar. O histórico de varredura de participantes é atualizado quando um trecho desperta para evitar contatos por posições antigas.

Na verificação visual local: 48 veículos ativos na largada, 96 na conexão, 72 na segunda área central e 48 perto da chegada. Participantes espalhados podem exigir os 96 ativos simultaneamente. Não há limite artificial que retire o trânsito de outro participante para economizar CPU. As consultas continuam separadas por trecho/fluxo, sem comparar todos os 96 entre si. Medição headless com seis participantes: aproximadamente 2,5 ms por passo na largada e 5–6 ms nas transições/com participantes espalhados; isso não mede o custo gráfico nem garante FPS. O custo não dobra durante todo o percurso, mas aumenta quando os dois trechos são necessários.

## Organização

### Primeira composição de ambientação

`street_dressing.gd` coordena duas fileiras de seis fachadas estreitas inspiradas no comércio urbano vietnamita, seis conjuntos de mesas/bancos da amostra vietnamita com parasóis Kenney e uma scooter estacionada. `street_shopfronts.gd` constrói fachadas em tons ocre, verde e coral, com varandas, grades, persianas, toldos, letreiros em inglês preparados com `tr()`, aparelhos de ar-condicionado, caixas de água e cabos junto às fachadas. Bandeiras e pórtico FINISH foram removidos a pedido do usuário. A chegada conserva a marcação de chão e a faixa de piso quente; a posição de vitória não muda. Detalhes opacos são agrupados em MultiMesh por material e por fileira, sem recursos recriados a cada frame. Peças muito finas não projetam sombra para evitar ruído visual. As malhas, materiais e cenas são compartilhados; não há animação, física adicional ou criação por frame. As composições principais ficam na retaguarda da largada e da chegada, sem ocupar a pista; dois conjuntos menores ficam fora dos limites laterais na calçada intermediária. A fileira de largada foi recuada para manter os seis personagens visíveis. Os limites de partida/chegada mantêm os colisores anteriores, com apresentação de guia baixa em vez das paredes azuis do blockout. A calçada/piso visual se estende sob as fachadas; a câmera mantém tamanho/ângulo e enquadra um pouco mais adiante no final para mostrar o fundo.

Assets locais: `assets/kenney_city-kit-commercial_2.1` (Kenney, CC0, licença preservada na pasta) e `assets/psx-vietnam-street-free-sample/std` (tsang1, licença preservada em `LICENSE.txt`). A amostra contém apenas mesa, banco vermelho e chapéu cônico; usamos mesa e banco Standard. As fachadas estreitas desta versão são geometria própria, sem importar os prédios do pack completo. Carrinhos e capacetes ainda não estão incluídos. Não foi feita compra/download extra. Esta composição valida escala e leitura antes de ambientar os 47 m.

`./tools/run_tests.ps1 -Tests street_dressing,street_route_visual,street_route` verifica ausência de colisores novos, custo de desenho com/sem os conjuntos, visual em largada/chegada, seis personagens e travessia real. A revisão anterior adicionava 18–28 chamadas; a composição ampliada mantém orçamento de menos de 100 chamadas adicionais nos enquadramentos de largada/chegada (medidos pela suíte). São contagens dependentes da câmera, não uma garantia de FPS.

### Trânsito com trocas de faixa e motos

Carros decidem ocasionalmente mudar para uma faixa vizinha do mesmo sentido. A preparação dura 0,45 s e a manobra leva 1,2 s com interpolação suave, sem indicador luminoso adicional. O planejador verifica o espaço previsto ao longo de toda a trajetória, incluindo motos e veículos já em manobra. A mudança é reavaliada durante a execução: se necessário, o avanço lateral espera enquanto o carro continua seguindo a via. A velocidade se ajusta ao veículo à frente e há um limite de avanço para não atravessá-lo. A entrada após a reciclagem espera fora da tela se o espaço de reaparição estiver ocupado.

Motos usam scooters em três cores, menores e mais rápidas que os carros, ajustadas uniformemente para caber no espaço de até 1,6 × 0,45 m. Seis circulam em cada corredor interno de cada trecho (`z = 4.5, 1.5, -5.5, -8.5` no primeiro trecho; subtrair 23,5 m no segundo); não usam a área central segura nem as calçadas. Carros respeitam sua passagem antes de mudar de faixa. Modelos acompanham suavemente a direção real do deslocamento durante a troca de faixa e voltam a se alinhar ao terminar ou interromper a manobra. Reset restaura a orientação da via. A orientação é visual; os limites de contato continuam alinhados aos eixos. Colisores continuam alinhados aos eixos, medidos dos limites visuais, incluindo espelhos, e são reutilizados entre instâncias com as mesmas dimensões.

O contato relativo varrido também cobre trajetórias diagonais. Avanços grandes são subdivididos em passos de até 0,04 s, preservando o caminho curvo e o movimento simultâneo do participante. A consulta de brechas da IA inclui carros em manobra e motos, sem consultar próximos sorteios do planejador. `traffic_seed = 0` é o padrão: cada nova rodada sorteia posições iniciais, velocidades individuais e decisões de manobra. Vagas espaçadas recebem pequenos deslocamentos aleatórios para evitar sobreposição inicial. Cada carro sorteia um perfil de cruzeiro relativo à faixa: lento (68–82%, chance 25%), médio (90–105%, chance 50%) ou rápido (115–128%, chance 25%). A velocidade efetiva continua respeitando o veículo à frente. O ritmo das scooters varia ±5% por corredor. Uma semente diferente de zero reproduz toda a configuração para testes (por exemplo, 1701). `lane_changes_enabled` permite desligar as manobras para testes isolados. Pausa congela tráfego e manobras; replay restaura as faixas e sorteia uma nova configuração; com semente fixa, reproduz a configuração anterior. Pausar/retomar não sorteia novamente.

`street_lane_changes.gd` contém as decisões de manobra e espaçamento, separado da movimentação e dos contatos. Malhas, materiais e colisores de carros/motos são compartilhados. Não há pooling nem recursos físicos recriados por frame.

### Pelotões de scooters

Cada corredor mantém seis scooters, distribuídas em grupos sorteados de uma, duas ou três por rodada. Cada intervalo entre integrantes tem seu próprio espaçamento de centro a centro, sorteado entre 2,6–5,5 m. O espaço restante do circuito é distribuído em brechas desiguais de pelo menos 8 m entre grupos, incluindo a emenda fora da tela. Isso cria motos isoladas, duplas e trios sem repetir uma grade uniforme. A fase inicial de cada corredor é independente, sem sincronizar todos os corredores.

Os grupos do mesmo corredor compartilham o ritmo para preservar as brechas. Seguidores ajustam a velocidade pela distância e velocidade do integrante à frente, com recuperação limitada a 2 m/s acima do cruzeiro, sem teleporte. A frenagem e o limite de avanço existentes continuam prevalecendo diante de carros ou outras scooters. Bloqueios podem fragmentar temporariamente os grupos; a recuperação do espaçamento depende do trânsito. A reciclagem continua individual fora da tela, com verificação de espaço de entrada.

### Empurrão na travessia

Preparação de 0,12 s e recuperação de 0,22 s, com intervalo de 1,35 s após uma tentativa que acerta. Errar reduz a espera restante para até 0,35 s. Um clique feito até 0,14 s antes de o personagem ficar disponível é guardado brevemente; não há repetição automática ao segurar o botão esquerdo. Pausa, atropelamento, reset e fim de corrida limpam esse comando.

A seleção tolera um cone frontal mais amplo (produto escalar mínimo 0,65, aproximadamente 49 graus de cada lado) e prioriza proximidade/alinhamento dentro do alcance existente de 1,30 m, com caminho livre. Ao começar, o gesto corrige a direção para esse adversário, sem perseguir o alvo durante a preparação. Quem empurra conserva 90% da velocidade desejada, inclusive correndo. Impulso de 2,6 m/s, reação de 0,18 s, proteção contra acertos repetidos, chance de queda de 20% e regras de dano aliado não mudam. Bots usam o mesmo comando. A pose procedural lê os tempos por instância sem recriar animações.

`tests/street_push.gd` cobre aquisição diagonal, contato e deslocamento reais, força limitada, atraso antes do contato, erro por afastamento, tentativa pelas costas, obstrução, comando antecipado e preservação da velocidade na corrida. A suíte visual captura preparação e contato do novo gesto.

### Pegada assistida e puxão

Este modo configura todos os participantes com `grab.assisted = true`, preparação de 0,06 s e intervalo de tentativa de 2,2 s. Os testes isolados mantêm os valores base. Segurar o botão direito conserva uma busca ativa por adversários próximos; não é necessário clicar novamente depois de errar. Sem candidato válido, a espera é só 0,10 s; uma tentativa que esgota a janela de aproximação volta a ficar disponível em até 0,22 s. Soltar, pausar, reiniciar, terminar a corrida ou ser atropelado cancela essa busca.

A aquisição considera até 1,20 m, aceitando lados e tolerando a direção de olhar quando já há muita proximidade. A preferência é pelo adversário mais próximo e à frente, sempre com caminho livre e as proteções existentes. Durante uma janela de 0,30 s, o personagem pode dar um pequeno passo físico para alcançar o alvo (assistência limitada a aproximadamente 0,45 m). Sprint não é cortado durante essa aproximação. O vínculo só se estabelece dentro do alcance real de 0,78 m; braços não esticam para criar uma pegada distante.

Depois do contato, manter o botão e mover permite puxar. A velocidade do agarrador fica limitada a 2,4 m/s, e sua velocidade de condução é compartilhada com a vítima, somada a uma pequena resposta de aproximação/resistência. Ambos continuam usando `move_and_slide`, com gravidade e colisões; nenhuma posição é reescrita para acompanhar o agarrador. A resistência ao afastamento é calculada em relação ao movimento comum, permitindo transportar a pegada em vez de travar os dois no lugar. O limite de 1,8 s, as solturas por impacto/obstáculo e a proteção após largar continuam valendo.

`tests/street_grab.gd` verifica aquisição lateral rápida, aproximação real sem vínculo à distância, repetição ao segurar, puxão movendo os dois corpos contra resistência da vítima, limite de deslocamento por passo, contato próximo, bloqueio por parede e cancelamento. `street_visual` também mede o contato das palmas após a aquisição assistida e durante o puxão.

- `street_route.gd`: dimensões e etapas da travessia.
- `street_route_traffic.gd`: coordenação dos fluxos, ativação por todos os participantes/câmera e encaminhamento de contatos/consultas.
- `street_match.gd`: coordenação, entrada, orientação, respawn, equipes e resultado; deriva da arena de interação para reutilizar o registro e a resolução de empurrões/pegadas.
- `street_crash.gd`: impacto, deslocamento físico, queda animada e pedido de respawn por participante.
- `street_camera.gd`: enquadramento e conversão dos eixos da tela para o chão.
- `street_scenery.gd`: piso, faixas, calçadas, área segura e limites neutros.
- `street_traffic.gd`: composição e deslocamento dos veículos, varreduras de contato e consulta de brechas.
- `street_lane_changes.gd`: escolha e revalidação de manobras, espaçamento e ajuste de velocidade.
- `street_scooter_packs.gd`: composição, ritmo e acompanhamento dos pelotões, incluindo recuperação do espaçamento após bloqueios.
- `street_vehicle.gd`: veículo/colisor e teste de segmento contra seus limites expandidos.
- `street_vehicle_models.gd`: seleção dos modelos/cores, cache de cenas e colisores, escala uniforme, orientação e alinhamento das rodas ao chão. Malhas e materiais importados são compartilhados; planos de sombra do pack ficam ocultos em favor das sombras reais.
- `street_vehicle_batch.gd`: agrupa peças opacas imóveis com o mesmo material, camada e modo de sombra em malhas compartilhadas por modelo/cor. Preserva posições, normais, UVs e materiais importados. Vidros mantêm suas malhas e limites separados para preservar transparência/ordenação; rodas, guidões e suas hierarquias continuam independentes. A construção acontece somente no primeiro uso de cada modelo, nunca durante atualização do trânsito, manobra ou respawn. Os arquivos GLB originais permanecem intactos.
- `street_wheels.gd`: rotação procedural por distância percorrida/raio medido do pneu, em carros e scooters. As rodas dianteiras esterçam pela curvatura real do veículo, com suavização e correção ao sair da curva. Parar ou pausar não avança a rotação; reset/reciclagem restaura a pose. Apenas transformações por instância mudam, sem simulação de suspensão ou novos recursos por frame.
- `street_scooter_rider.gd`: piloto visual usando o modelo-base compartilhado, aparência configurada por `street_traffic.rider_appearance` e pose `Driving`, ajustada uma vez ao banco/guidão/apoios com solução de braços e pernas sem alongamento. O descanso fica oculto. Pilotos acompanham a scooter, sem controle, colisão adicional ou entrada no registro `actors`; não alteram as regras das equipes. Malhas e material facial neutro são compartilhados; poses permanecem por instância, sem atualização por frame.
- `street_bot.gd`: decisões de travessia/interação.
- `street_hud.gd`: ajuda, pausa e resultado, sem regras de trânsito ou corrida.

A arena de empurrões ganhou apenas fábricas pequenas para escolher cenário, bot, câmera e HUD, mantendo seus padrões e comportamento. Personagens, aparências, animações e `grab_action.gd` permanecem compartilhados. Câmera/entrada da Índia e do metrô não foram modificadas.

## Verificação

`./tools/run_tests.ps1 -Tests street_route,street_route_visual` verifica o percurso padrão de 47 m: ativação distante por adversário fora da câmera, colisão real/queda/respawn no segundo trecho, reativação sem varredura antiga, pausa, replay, câmera próxima, chegada nova, vitória de aliado e um bot completando toda a travessia. A suíte visual captura largada, conexão, segunda área central, chegada, resultado e janela menor com seis participantes. As suítes de mecânicas abaixo configuram explicitamente `section_count = 1` para manter cenários isolados e reproduzíveis.

`./tools/run_tests.ps1 -Tests street_vehicle_render` compara na Godot as 12 variantes (nove carros e três scooters com pilotos), incluindo rodas giradas/esterçadas, com e sem agrupamento. Verifica a imagem, redução de chamadas de desenho e compartilhamento das malhas geradas. Capturas são locais/ignoradas pelo Git. Na medição local em 1280 × 720, o catálogo passou de 759 para 447 chamadas; no enquadramento normal da rua com os mesmos 48 veículos e semente 1701, passou de 1169 para 602 (aproximadamente 49% menos). Essas contagens incluem o restante da cena e dependem da câmera/sombras; não representam uma garantia de aumento equivalente de FPS. A comparação do catálogo teve erro médio de 0,14 por canal na escala 0–255, com 0,27% dos pixels amostrados excedendo o limiar de diferença.

### Consultas e orçamento de CPU

O acompanhamento filtra por sentido e descarta veículos atrás ou distantes demais para limitar velocidade/frenagem. A previsão lateral de 0,4 s é calculada uma vez por veículo em cada passagem de atualização de velocidades; o cache termina antes de mover os veículos, e chamadas isoladas consultam o estado atual. Velocidades continuam atualizadas na mesma ordem, sem cache da posição longitudinal. Manobras filtram envelopes laterais (incluindo a faixa original em caso de reciclagem), reutilizam a trajetória candidata e evitam previsões detalhadas para vizinhos sem possibilidade de contato.

Bots consultam brechas a cada 150 ms enquanto esperam, usando respostas positivas imediatamente, e avaliam empurrão/pegada a cada 120 ms. As consultas são defasadas por participante. Movimento, frenagem do personagem, contatos varridos, acompanhamento e revalidação das manobras continuam em todos os passos de física. Pausa congela os intervalos; respawn/replay limpa a decisão anterior.

`./tools/run_tests.ps1 -Tests street_bot_schedule` verifica frequência, defasagem, espera segura, início de movimento após consulta fresca, personagem inativo e reset. A suíte `street` continua exigindo que um bot complete uma travessia real.

Medição local de CPU, reproduzível com `Godot --headless --path . --script res://tools/profile_street.gd`: 48 veículos, semente 1701, 600 passos de 1/60 s, bots desligados. Antes: média 4,99 ms e percentil 95 de 8,46 ms; depois: média 2,51 ms e percentil 95 de 3,04 ms. São observações dessa execução/máquina, sem garantia de FPS: o ensaio exclui renderização e decisões dos bots. O custo visual dos modelos e sombras continua existindo.

`./tools/run_tests.ps1 -Tests street_packs` verifica grupos de uma a três scooters e variação dos espaçamentos em quatro sementes, espaçamento seguro, perfis de velocidade distintos, tentativa de reagrupamento, frenagem do seguidor e passagem real por um ponto de travessia em ambos os sentidos por mais de duas voltas, exigindo intervalos curtos dentro dos grupos e brechas maiores entre eles.

`./tools/run_tests.ps1 -Tests street_wheels` verifica todas as variantes: rodas identificadas, giro proporcional ao raio, pivô fixo no cubo, esterçamento somente dianteiro, correção na saída, parada, reset e independência entre veículos. Também verifica descanso oculto e contato do piloto com banco, guidão e apoios nas scooters. `street_visual` inclui capturas próximas da manobra com as rodas esterçadas e do piloto sentado.

`./tools/run_tests.ps1 -Tests street_crash,street_crash_visual` verifica queda antes do respawn, impulso real, bloqueio de ações e novos contatos, pausa/retomada, reset, vitória de aliado, soltura da pegada e restauração da cápsula/colisões. A suíte visual usa um carro em movimento, verifica a cabeça próxima ao chão, a permanência deitado e o retorno à calçada em pose ociosa.

`./tools/run_tests.ps1 -Tests street,street_visual`

`street` verifica tráfego real, movimento/orientação, pegada, contato varrido com veículo atravessando o personagem em um único avanço, retorno à calçada, proteção, salto, reciclagem, pausa, resultados/replay, seis vagas, vitória de aliado após atropelamento local, empate e um bot completando a travessia real. `street_visual` verifica enquadramento, W relativo à tela, ausência de giro pelo mouse, área segura, resultado e ajuda em janela menor. Capturas `tests/street-*.png` e `.png.import` são locais e ignoradas pelo Git.

Executar também `./tools/run_tests.ps1 -Tests street_traffic`. Verifica 24 carros/24 scooters, bloqueio de mudança por carros ou motos, proibição de cruzar o canteiro, preparação anterior ao deslocamento, conclusão real de manobra, pausa, atropelamento diagonal, moto rápida, reciclagem com entrada ocupada e reset. Simula 30 s de tráfego em três sementes, exigindo várias trocas concluídas e ausência de sobreposição entre veículos na área visível.




### Pesquisa de texturas urbanas

A primeira tentativa com pavimento PBR detalhado foi substituída por placas grandes e suaves para combinar com os demais minigames. Direção recomendada: placas ou ladrilhos de concreto com juntas legíveis, cinza quente/desaturado, desgaste suave e relevo discreto, sem ruído fotográfico forte. A textura local ground_tiles_12 tem pedras/terra alaranjada e não foi escolhida para esta rua.

Packs pesquisados e fornecidos localmente pelo usuário:
- https://juliovii.itch.io/ftp-bricks-pavement — primeira opção de pavimento estilizado; nove materiais PBR, licença CC-BY declarada pelo autor.
- https://juliovii.itch.io/ftp-asphalt-01 — nove alternativas de asfalto para testar junto ao pavimento; CC-BY declarada pelo autor.
- https://polyhaven.com/a/square_cobblestone — placas cinza de concreto desgastado, CC0; opção mais realista a adaptar reduzindo contraste/relevo.

Preferir uso em 1K, repetição em escala de mundo e normal suave. Não usar displacement ou novas peças de física para as juntas. 
### Texturas aplicadas ao mapa

`street_ground.gd` e `street_ground.gdshader` compartilham três materiais estilizados. A pista usa a paleta azul-acinzentada do blockout; calçadas e canteiros usam placas de concreto em cinza quente, de 3 × 1,65 m, com fiadas desencontradas com juntas suavizadas por derivadas de tela e variação mínima entre peças. A chegada usa placas em tom quente de 0,55 m. A projeção em XZ global mantém as juntas alinhadas entre blocos. As imagens importadas entram apenas como uma sugestão de cor muito desfocada (mip 5), sem exibir rachaduras ou granulação. Normal maps e rugosidade fotográfica não são usados: o piso tem iluminação simples, rugosidade 0,88 e reflexo discreto, alinhados à apresentação limpa dos outros minigames. Não há deslocamento nem mudança de colisão.

O jogo carrega somente três mapas de cor de 1024 × 1024 de `assets/textures/street`, com mipmaps. Os seis derivados de normal/rugosidade da tentativa anterior permanecem disponíveis, mas não são carregados pelos materiais atuais. Os arquivos originais continuam intactos. `tools/build_street_textures.gd` reproduz os derivados offline; requer FFmpeg no PATH para decodificar os EXRs DWA. O jogo não precisa de FFmpeg. Créditos/licenças estão em `assets/textures/street/README.md`.

A suíte `street_dressing` verifica os mapas 1K em todas as seis superfícies principais do percurso; `street_route_visual` verifica leitura de seis personagens, chegada e redimensionamento. Materiais compartilhados, sem novas malhas ou colisores e sem novas camadas de desenho para as juntas.

### Canteiros gramados

Cada seção recebe um canteiro com duas faixas de BinbunGrass de 36,3 × 1,76 m e uma passagem pavimentada de 3,2 m no centro. Cada faixa usa 450 tufos baixos em um MultiMesh. As faixas compartilham malhas e materiais, com vento no shader e sem colisores. Na câmera do primeiro canteiro, o teste visual mediu quatro chamadas de desenho adicionais.
