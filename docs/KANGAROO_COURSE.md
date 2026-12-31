# Kangaroo Course

Abrir `scenes/kangaroo_course.tscn` e pressionar F6. Esta é a cena jogável do minigame. WASD dirige, mouse orienta, segurar Espaço encadeia saltos, V alterna primeira/terceira pessoa, R retorna à largada. Esc abre a pausa (`scripts/ui/practice_pause.gd`).

## Novo mapa: Bhop Circuit / Australian Coast

Abrir `scenes/kangaroo_circuit.tscn` e pressionar F6. É uma segunda cena jogável que reutiliza a partida, o movimento, as câmeras e os personagens do Kangaroo. O Outback continua em `scenes/kangaroo_course.tscn`.

O circuito contém 48 saltos na linha principal, seis trechos de oito saltos, duas superfícies de checkpoint e um atalho de seis saltos que substitui os oito do slalom. A revisão estrutural troca a sequência de caixas por discos, losangos, triângulos, cruzes, vigas estreitas, plataformas em L/T/U e rampas inclinadas. Distâncias, larguras, orientação e alturas variam dentro de cada trecho. As cavidades das plataformas em U têm colisão vazada; rampas têm colisão inclinada. Paredes, portais e pilares são obstáculos sólidos. A primeira ambientação costeira reveste os apoios com rocha clara, os descansos com madeira e os obstáculos com madeira marcada em verde-petróleo. O atalho e a chegada conservam tom mais dourado. A chegada é um apoio físico, sem adicionar regra de vitória ou cronômetro.

| Trecho | Estrutura e intenção |
|---|---|
| Rhythm | Disco, L, losango, cruz, rampa, triângulo e T; alternância de saltos curtos, diagonais e vãos longos. |
| TowerClimb | Sete degraus de 0,85–1,15 m, somando 7,1 m de subida. Colunas de bases alinhadas tornam a altura legível; curva de 90° até o primeiro checkpoint. |
| WallSlalom | Portais altos em plataformas vazadas intercalados com viga, L e losango. Atalho paralelo com cinco apoios menores, formatos variados e saltos que exigem embalo. |
| Spiral | Meia-volta de raio 14 m com 3,7 m de subida adicional e retorno à altura de entrada. Paredes na borda interna e pousos de formatos distintos; segundo checkpoint no fim. |
| BrokenDescent | Perda de 8 m de altura, quedas de até 2 m alternadas com retomadas de 0,9 m; vãos e diagonais irregulares, rampa, cruz, viga e aletas laterais. |
| PrecisionFinale | Apoios menores, duas passagens junto a pilares, rampas e mudanças de nível até a chegada. |

Referências pesquisadas: [bhop_eazy, de 31K4L](https://gamebanana.com/mods/124913) e [bhop_lego2, de Tony Montana](https://steamcommunity.com/sharedfiles/filedetails/?id=437397337). A ficha do segundo o descreve como um percurso intermediário. A seleção de clássicos também foi cruzada com o [guia comunitário de bhop](https://steamcommunity.com/sharedfiles/filedetails/?id=2888297586), que cita bhop_badges e bhop_arcane_v2. A aplicação ao circuito é uma interpretação autoral: modularidade, ritmo de blocos, mudanças de direção e escolha de linha. Não foram importados mapas, medidas, texturas ou mecânicas de boosters/teleportes dessas referências.

`tools/build_kangaroo_circuit.gd` gera `scenes/minigames/kangaroo/maps/bhop_circuit.tscn`. `tools/kangaroo_circuit_shapes.gd` constrói prismas poligonais com malhas e colisores convexos reutilizados por formato e dimensão; polígonos côncavos são decompostos sem fechar os recortes. A cena gerada é editável na Godot; executar novamente a ferramenta substitui edições manuais. As estruturas ficam nos grupos dos seis trechos, enquanto `Route` e `InnerRoute` guardam as marcações de validação. Não há geração por frame nem mudanças no controlador de movimento.

Regenerar: `Godot --headless --path . --script res://tools/build_kangaroo_circuit.gd` (usar o executável local).

Validar: `./tools/run_tests.ps1 -Tests kangaroo_circuit,kangaroo_circuit_visual,kangaroo_maps,kangaroo_movement -TimeoutSeconds 120`. O teste físico realiza os 48 saltos e os seis do atalho dentro do limite de velocidade, verifica o colisor do apoio seguinte, seis nascimentos, checkpoints individuais, orientação após queda e reinício. Também verifica a subida e descida totais, colisão das paredes, abertura do portal, recorte em U e inclinação física da rampa. Cada salto é ensaiado individualmente; o teste não equivale a uma corrida contínua de jogador. A suíte visual captura largada, pontos críticos nas duas câmeras, visão geral, seis trechos e janela menor. Capturas são locais e ignoradas pelo Git.

### Primeira ambientação: costa australiana

Referência visual: [Great Ocean Road, Tourism Australia](https://www.australia.com/en/places/melbourne-and-surrounds/guide-to-the-great-ocean-road.html), com praias, falésias e rochedos no oceano. A vegetação baixa e a aproximação de sheoaks seguem a direção de [dunas, scrub e paisagens costeiras documentadas por Parks Victoria](https://www.parks.vic.gov.au/-/media/project/pv/main/parks/documents/get-into-nature/conservation-and-science/caps/great-otways-conservation-action-plan-cap.pdf). É uma composição original inspirada nessa costa, sem reprodução geográfica de uma praia específica.

- `tools/kangaroo_coast.gd` gera praia curva, dunas, falésias, rochedos em camadas, tufos e arbustos esparsos e árvores estilizadas moldadas pelo vento. Bandeiras vermelhas/amarelas enquadram a largada.
- `scenes/minigames/kangaroo/maps/coast/` guarda shaders compartilhados para rocha estratificada com topo mais claro, madeira desgastada, mar com ondas/espuma e céu com nuvens leves. A onda altera apenas a apresentação; não há física de água.
- Bases visuais prolongam as plataformas rochosas até a água; descansos recebem estacas de madeira. Os apoios, superfícies inclinadas, recortes e colisores jogáveis mantêm sua forma e posição. A areia e o mar ficam abaixo do plano de recuperação próximo à rota; os paredões e a vegetação ficam fora do corredor de saltos.
- O cenário não cria colisores. A água fica a -9,6 m e a recuperação continua a -7 m. Quedas, checkpoints individuais e reinício permanecem sob controle da partida compartilhada.
- A geometria é gerada pela ferramenta e salva na cena, com semente fixa, recursos compartilhados e sem geração de objetos durante a partida. Apenas os shaders do mar usam tempo para animação. Não foram incorporados assets externos nem sons nesta etapa.

Esta etapa estabelece paisagem, materiais, iluminação e leitura geral. Rochas e árvores ainda são aproximações procedurais. O refinamento artístico de erosão, vegetação, objetos costeiros e áudio permanece para etapas posteriores. As capturas da suíte visual incluem uma vista ampla da costa e vistas jogáveis dos trechos críticos; o teste físico também confirma a ausência de colisores no cenário e a água abaixo do limite de queda.

## Percurso original: Outback

A linha principal tem 40 saltos, divididos em cinco trechos. A largada mede 12 × 12 m e os apoios de transição medem 6 × 6 m.

| Trecho | Leitura do salto |
|---|---|
| Travessas | Cruzes giradas alternam braços largos e ligações estreitas, mudando a superfície disponível para decolar. |
| Terraços | Prateleiras em L sobem e descem junto a faces rochosas altas, exigindo atenção à lateral. |
| Bifurcação | O arco externo oferece apoios em T com diferentes bordas de decolagem. A linha interna economiza dois saltos em cinco blocos menores e exige mais embalo na entrada. |
| Beiradas | Portais em U abertos no topo acompanham o zigue-zague. As paredes laterais delimitam a passagem do canguru. |
| Vãos finais | Pontes partidas com braços laterais e aletas verticais sobem em patamares e descem até a chegada. |

A progressão de treino foi inspirada em [bhop_training_dev](https://gamebanana.com/mods/126236), e a escolha de linha em [bhop_fur](https://gamebanana.com/mods/125103), ambos de Counter-Strike: Source. As posições e dimensões são próprias. Os apoios verde-sálvia dão espaço para recuperar o ritmo. Uma queda abaixo de -5 m retorna ao último ponto de recuperação individual.

## Implementação

- `scenes/minigames/kangaroo/maps/outback/geometry.tscn` contém plataformas e colisores editáveis. Mesh e colisão pertencem ao mesmo StaticBody3D. `Route` contém pontos de validação e `Spawn` define a largada.
- `tools/build_kangaroo_course.gd` reconstrói a estrutura a partir dos parâmetros autorais. Alterações manuais na cena serão substituídas ao reconstruir.
- `kangaroo_match.gd` coordena entrada, câmera e registro de participantes. `team_size` aceita 1–3, padrão 1, com bots parados nesta etapa estrutural. A formação comporta os seis participantes na largada.
- `kangaroo_actor.gd` executa movimento e colisão. `kangaroo_movement.gd` define controle arcade, com limite 10,5 m/s e ganho de 0,7 m/s por salto com direção.
- `kangaroo_visual.gd`, `kangaroo_rig.gd` e `mounted_motion.gd` mantêm apresentação, rig e animação por instância. Configuração de movimento, formas e malhas imutáveis são compartilhadas.

O canguru original é de **jetsu**, sob [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). A preparação remove o piso visual, ajusta escala, suaviza normais e adiciona rig procedural. Preservar atribuição na distribuição. [Modelo original](https://sketchfab.com/3d-models/kangaroo-47df3b3f885a4c6c97b6044f7507d5b1).

## Verificação

`./tools/run_tests.ps1 -Tests kangaroo_course,kangaroo_movement,kangaroo_visual,kangaroo_course_visual`

`kangaroo_course` verifica seis nascimentos válidos, saltos físicos entre as marcações da linha principal e do atalho e recuperação por queda. Cada salto usa velocidade dentro do limite do controle, realiza decolagem e verifica pouso no apoio seguinte. `kangaroo_movement` cobre aceleração, direção e frenagem em uma fixture de chão isolada. `kangaroo_visual` cobre poses e contato das mãos. `kangaroo_course_visual` verifica as duas câmeras e gera vistas da largada e do percurso. As fixtures de teste não são cenas jogáveis. Capturas permanecem locais e ignoradas pelo Git.

## Direção proposta para ambientação australiana

Uma travessia por um leito de rio seco entre paredões do outback conecta os obstáculos a uma paisagem coerente. Terra vermelha, gargantas e cursos de água com river gums são referências documentadas pela [Tourism Australia](https://www.australia.com/en/facts-and-planning/getting-around/outback-road-trip.html). A primeira etapa da ambientação está implementada com geometria procedural low poly, salva na cena do percurso.

| Estrutura atual | Aplicação visual proposta |
|---|---|
| Cruzes e travessas | Troncos caídos e passarelas de manutenção com apoios largos nas interseções |
| Terraços em L | Lajes de arenito escalonadas junto a uma falésia |
| Apoios em T e atalho | Bifurcações de passarelas sobre um leito seco |
| Portais em U | Fendas entre paredes erodidas, com céu aberto e passagem larga |
| Pontes partidas | Restos de uma ponte rural intercalados com saliências rochosas |
| Áreas de descanso | Bancos de areia e mirantes naturais com espaço para retomar o embalo |

Paleta proposta: ocre e terracota nas rochas, areia clara nas superfícies de pouso, verde acinzentado nos eucaliptos e azul vivo no céu. Manter o topo das superfícies jogáveis mais claro que as laterais. A vegetação deve ficar fora das linhas de salto e das câmeras.

Organizar o percurso em uma garganta aberta permite colocar terreno abaixo dos obstáculos e substituir a aparência de blocos flutuantes. O terreno visual pode ficar abaixo do limite de queda, preservando a recuperação atual. Silhuetas de mesas rochosas no horizonte e eucaliptos esparsos dão escala sem poluir a leitura. Áudio de vento e aves e poeira curta nos pousos podem completar a ambientação em etapa posterior.

Prioridade artística sugerida: primeiro terreno e paredões de fundo, depois revestimento das estruturas jogáveis mantendo seus colisores, por último vegetação, luz e efeitos. Validar as duas câmeras após cada etapa. O custo de cena pode ser contido com poucas malhas de rocha e tronco reutilizadas e materiais compartilhados.

## Checkpoint

A área de apoio depois da bifurcação, antes dos portais em U (Landing3), ativa um checkpoint individual ao pousar sobre ela. Passar no ar acima da área não ativa o ponto. Tanto a linha principal quanto o atalho chegam ao mesmo apoio.

Após uma queda, o participante retorna ao centro desse apoio, parado e orientado para os portais. Os demais participantes conservam seu próprio progresso. R reinicia a tentativa completa na largada e limpa os checkpoints de todos os participantes.

## Ambientação implementada

O gerador utiliza tools/kangaroo_outback.gd para construir chão vermelho a -8 m, formações de arenito em camadas, árvores estilizadas com troncos claros e copas verde-acinzentadas e tufos secos. A iluminação é quente com céu azul e horizonte arenoso. As superfícies de pouso são areia clara, as laterais terracota e os descansos verde-sálvia.

O cenário é gerado uma vez pela ferramenta e salvo na cena. Malhas e materiais são compartilhados entre instâncias. O módulo de ambiente não cria colisores. As formações ficam afastadas das marcações de ambas as rotas, com corredor aberto. A semente fixa permite regenerar a mesma composição. Colisões e checkpoint continuam definidos pela estrutura jogável.

### Assets para refinamento

A primeira versão usa apenas recursos procedurais próprios. Para a próxima etapa visual, priorizar um conjunto low poly com dois ou três eucaliptos de silhuetas distintas, tufos de capim seco e arbustos baixos, rochas/lajes de arenito e troncos caídos. Modelos GLB com escala consistente e licença de uso comercial documentada facilitam a integração. Sons de vento leve e aves australianas podem ser incorporados depois.

As árvores atuais são aproximações de silhueta e as formações são volumes estilizados. O revestimento das plataformas em madeira/rocha e a variação natural do terreno ainda são etapas artísticas pendentes.

## Performance measurement

Run the rendered benchmark with ./tools/run_tests.ps1 -Tests kangaroo_performance. It loads the actual course with six participants, measures five samples of 6,000 rider pose calls, exercises full idle motion controllers, and records the median of 120 uncapped frames. Frame timing freezes actor simulation after the CPU microbenchmarks. It measures this camera view with rendering and scheduling overhead. It does not measure a complete gameplay traversal. Hardware, driver caches and system load affect results.

Initial baseline on Godot 4.7.2 measured 123.706 ms for 6,000 idle rider pose calls, 127.240 ms for moving poses, 394.918 ms for full idle motion ticks and a 4.162 ms median frame interval.

Final repeated runs measured approximately 7.1–7.8 ms for idle rider poses (15.8–17.4× faster). Moving rider poses stayed around baseline. Full idle motion measured 334–392 ms. Median frame interval was approximately 3.96–4.15 ms, close to baseline and insufficient to claim a material whole-game FPS improvement.

Stationary rider IK is reused when lean and all relevant transforms match exactly. Neck contact queries are shared for identical mount transforms. Skeleton state remains per participant. The benchmark compares cached poses against forced recomputation, including changes in lean and parent rotation.

Scenery batching was tested with MultiMesh and merged meshes. It reduced draw calls, but complete-scene frame measurements did not demonstrate a reliable improvement on the development GPU. Those prototypes were removed. A bone-name/animal-pose caching prototype also slowed moving animation and was removed.

The 100× target was not reached. The isolated idle-pose gain must not be interpreted as an equivalent FPS improvement.

## Organização para novos mapas

A cena scenes/minigames/kangaroo/kangaroo_match.tscn contém a partida compartilhada. Cada cena jogável instancia essa partida e atribui uma PackedScene à propriedade map_scene. A entrada atual scenes/kangaroo_course.tscn mantém esse papel e aponta para maps/outback.tscn.

| Arquivo ou pasta | Responsabilidade |
|---|---|
| scripts/minigames/kangaroo/kangaroo_match.gd | Participantes, entrada, câmera, quedas e progresso individual |
| scripts/minigames/kangaroo/kangaroo_actor.gd | Movimento e colisões do personagem |
| scripts/minigames/kangaroo/kangaroo_movement.gd | Parâmetros de aceleração, salto e direção |
| scripts/minigames/kangaroo/presentation/ | Modelo, pose do cavaleiro, rig do canguru, animação, mira e patas em primeira pessoa |
| scripts/minigames/kangaroo/maps/kangaroo_map.gd | Configuração de largada, orientação e limite de queda |
| scripts/minigames/kangaroo/maps/kangaroo_checkpoint.gd | Superfície de checkpoint com posição e orientação de recuperação |
| scenes/minigames/kangaroo/maps/outback.tscn | Composição do Outback com geometria, iluminação e configuração |
| scenes/minigames/kangaroo/maps/outback/ | Geometria gerada e shader do céu do Outback |
| tools/build_kangaroo_course.gd e tools/kangaroo_outback.gd | Ferramentas de autoria específicas do Outback |

### Criar outro percurso

1. Criar uma cena Node3D em scenes/minigames/kangaroo/maps/ e atribuir kangaroo_map.gd ao nó raiz.
2. Adicionar geometria e colisões, iluminação e um Marker3D de largada. Configurar spawn_marker com o caminho relativo desse marcador.
3. Configurar fall_height na altura local do mapa e initial_yaw em radianos, relativo à orientação do nó raiz. A rotação do marcador de largada não é usada pela câmera. Reservar espaço para a formação de até seis participantes.
4. Para um checkpoint, atribuir kangaroo_checkpoint.gd a um StaticBody3D que suporte o jogador. Configurar respawn_offset em coordenadas locais sobre o piso e respawn_yaw em radianos, relativo à superfície. O pouso ativa o ponto individualmente.
5. Criar uma cena herdada de scenes/minigames/kangaroo/kangaroo_match.tscn e atribuir o novo mapa a map_scene. Team size e configuração de movimento podem ser definidos nessa cena jogável.

A partida instancia o mapa como Course. Nós Route e InnerRoute são marcações de autoria usadas pelos testes do Outback. Outros mapas podem organizar seus próprios pontos de validação. O runtime usa spawn_marker e as superfícies de checkpoint.

R reinicia a tentativa na largada, limpando os checkpoints. A queda retorna ao ponto individual registrado. As propriedades antigas spawn_marker, fall_height e initial_yaw da partida também atendem fixtures e cenas que fornecem um cenário diretamente.

tests/kangaroo_maps.gd constrói um segundo mapa de teste com largada deslocada, raiz rotacionada e checkpoint próprio. Ele exercita a mesma cena compartilhada de partida. Os testes do percurso Outback ficam em kangaroo_course e kangaroo_course_visual.

### Revisão da água após avaliação do Pixel Water Shader

A avaliação do shader de Taillight Games motivou uma implementação procedural própria em ocean.gdshader, com duas escalas de ruído para ondas, duas direções de ondulação nas normais e espuma fragmentada na praia. O shader completo fornecido não foi incorporado. Texturas externas, máscara de espuma via SubViewport, refração por tela, cores de vértice e sistema de flutuação não fazem parte desta adaptação. A profundidade visual continua aproximada pela distância da costa. TIME anima somente a apresentação. A validação visual passou no renderizador Compatibility, nas duas câmeras. Não foi medido um ganho de FPS.

### Água com profundidade e refração

A versão atual substitui a limitação anterior de profundidade aproximada. O shader lê cor e profundidade da câmera, reconstrói o fundo com a matriz de projeção inversa e usa a distância submersa para absorção e transmissão. A refração rejeita amostras de objetos à frente da água. Espuma de contato por profundidade acompanha as bases rochosas, somada à arrebentação costeira. Cáusticas procedurais aparecem nas partes rasas. Reflexo de céu usa aproximação por Fresnel, sem reflexão planar de objetos. Efeitos fora da tela e outros materiais transparentes têm as limitações habituais da captura da tela.

O ruído é salvo como textura periódica de 128 × 128 com mipmaps, gerada uma vez pela ferramenta. Isso substitui os vários cálculos trigonométricos por pixel. A malha concentra subdivisões perto do percurso e reduz densidade no horizonte. A água continua sem colisores ou alteração das regras. Não foi incorporado o gerenciador de flutuação do exemplo original.

Medição local em Compatibility, GTX 650 Ti, câmera fixa e 120 amostras sem VSync, com simulação dos atores parada. Antes da textura, a mediana com água foi 6,313 ms. Na configuração final com malha mais detalhada foi 5,893 ms, contra 4,677 ms com água oculta. Percentil 95 final com água de 8,235 ms. Esses valores incluem cena, renderização e agendamento, variam entre execuções e não são uma medição isolada de GPU nem garantia de FPS. O teste kangaroo_water_performance reproduz a comparação. A suíte kangaroo_circuit_visual verifica as duas câmeras e redimensionamento.

### Integração do repositório Taillight Games

A água ativa agora usa taillight_water.gdshader e taillight_water.tres, derivados do shader intenso e do material do repositório https://github.com/taillight-games/godot-4-pixelated-water-shader. As texturas de normais, espuma e distorção originais ficam em assets/third_party/taillight_water, junto à licença MIT e aos exemplos. Os caminhos de recursos do exemplo foram ajustados para essa pasta.

Mudanças locais no shader incluem animação com TIME, proteção de bases negativas em pow e intensidade reduzida da espuma. A amplitude foi limitada para manter o mar abaixo do plano de recuperação. O efeito inclui a pixelização original. A máscara projetada de espuma é uma textura estática de 512 × 512, gerada por autoria para praia e bases aproximadas dos apoios. Ela substitui a câmera de máscara do exemplo porque o cenário é estático. A máscara usa distâncias aos marcadores, não reproduz exatamente os recortes de cada plataforma nem acompanha objetos móveis. Não há flutuação nova no gameplay. As limitações de refração por captura de tela permanecem.

O shader procedural anterior fica disponível em ocean.gdshader para comparação, mas não é usado na cena gerada. Medição inicial do shader original integrado, na mesma GTX 650 Ti e câmera fixa, resultou em 6,808 ms de mediana com água contra 4,738 ms sem água. Isso é mais caro que a adaptação procedural anterior e não representa ganho de FPS. A suíte visual passou no renderizador Compatibility.

### Espuma por contorno da malha

A máscara anterior por distância aos marcadores foi substituída pela interseção dos triângulos das malhas com o plano SEA_LEVEL. A ferramenta acumula transformações dos nós, extrai os segmentos de corte e rasteriza uma faixa suave de 1,6 m em uma textura 1024 × 1024 cobrindo 400 m. Inclui praia, bases das plataformas, estacas e rochedos do cenário. Não usa os retângulos de colisão para preencher os recortes. O cálculo ocorre somente ao reconstruir a cena.

A amostragem da máscara usa filtragem linear com mipmaps. As coordenadas de normais e espuma passaram a ser contínuas, removendo a quantização round_to_pixel do efeito ativo. A espuma continua animada pela textura original. O contorno é estático no nível médio da água, com resolução de aproximadamente 0,39 m por texel. Não acompanha as pequenas deformações de vértices do shader de rocha nem cada crista individual das ondas.

Verificação visual concluída em primeira e terceira pessoa, incluindo plataformas vazadas e rochedos. Medição local após a alteração teve mediana 6,384 ms com água contra 4,573 ms sem água e percentil 95 com água de 8,805 ms. Não interpretar diferenças entre execuções como ganho garantido de desempenho.

### Ondulação costeira e arrebentação

Uma fase compartilhada controla o deslocamento vertical, a normal da ondulação, a formação de espuma na crista e o rastro que decai após a quebra. As frentes avançam em direção à praia, acompanhando a curva da costa com perturbações ao longo da margem. A faixa de quebra fica entre aproximadamente 1 e 32 m da linha costeira. A espuma junto às malhas conserva a máscara por interseção, com intensidade modulada pela passagem das ondas. As cores foram aproximadas do azul-esverdeado e das linhas claras de surf observadas nas referências aéreas de Anglesea e Point Roadknight. A composição segue estilizada.

A suíte visual captura a mesma câmera costeira antes e após 120 quadros para inspecionar o deslocamento. Testes visuais e benchmark passaram. A mediana local foi 8,569 ms com água contra 5,109 ms sem água, com percentil 95 de 9,363 ms com água. Essa versão custa mais que a água sem arrebentação. A deformação é visual e não simula a dinâmica de fluidos nem a refração física das ondas em torno de cada rochedo.

### Referências fotográficas fornecidas pelo usuário

A revisão usa a foto diurna como referência principal da água, com mar azul-acinzentado, frentes de quebra mais espaçadas e espuma residual distribuída pela zona rasa. A extensão de quebra chega a cerca de 60 m, com comprimento de onda aproximado de 20 m. Uma segunda escala de textura fragmenta o rastro e o retorno da água perto da praia. A espuma perde intensidade à distância para reduzir linhas brancas no horizonte. A foto de luz dourada permanece como referência de paisagem, sem reproduzir sua iluminação de pôr do sol nesta revisão.

As duas fotos orientam a composição visual, sem importação das imagens como assets. A suíte visual passou. O benchmark desta rodada apresentou variação elevada inclusive sem água, por isso seus números não devem ser comparados diretamente aos das rodadas anteriores. O efeito permanece uma aproximação estilizada, sem simulação física de fluido.

### Revisão da paisagem a partir das fotos

O cenário agora usa um planalto costeiro com queda mais abrupta, variações laterais de erosão e topo suavemente ondulado. O material coastal_ground.gdshader separa areia seca dourada, faixa molhada escura, rocha ocre estratificada e cobertura verde-oliva. Os rochedos afastados usam uma malha contínua com anéis irregulares, substituindo os cilindros sobrepostos. A vegetação baixa do topo é combinada em uma malha compartilhada para evitar milhares de chamadas de desenho. A iluminação diurna tem preenchimento mais neutro, menos névoa e nuvens alongadas.

A foto diurna continua como referência principal de exposição e a primeira orienta as cores da rocha. Esta composição não reproduz o pôr do sol da primeira imagem. Testes do percurso e das duas câmeras passaram durante a revisão. O resultado ainda tem geometria e materiais procedurais estilizados, sem atingir o detalhamento fotográfico das referências.

### Água restaurada e assets locais da costa

A cena ativa voltou a ocean.gdshader, a água procedural clara anterior à integração do repositório Taillight. O material não usa o shader nem as texturas Taillight. Os arquivos de referência permanecem locais, mas não participam do mapa ativo. A máscara de espuma por contorno do shader Taillight também deixou de ser gerada.

As falésias ganharam recuos, variação ampla de altura e depressões que dividem o paredão em trechos. A textura periódica de linhas foi substituída por manchas e camadas descontínuas por ruído. A luz lateral mudou de direção para destacar os volumes.

Foram incorporados Rock_Medium_1/2/3, Bush_Common e Grass_Common_Short/Grass_Wispy_Short/Grass_Wispy_Tall do Stylized Nature MegaKit Standard, de Quaternius. Licença CC0 preservada em assets/Stylized Nature MegaKit[Standard]/License_Standard.txt. O módulo tools/kangaroo_coast_assets.gd normaliza os modelos, varia tamanho/orientação e combina geometria por modelo/material na autoria. A folhagem recebeu acabamento verde-oliva porque o material de origem usa uma máscara de cor vermelha. As rochas ficam parcialmente enterradas na encosta. A distribuição alterna manchas densas e áreas abertas, sem colisores novos.

As verificações de percurso físico, câmeras e benchmark passaram nesta revisão. Última amostra local com os assets visíveis teve mediana de 8,013 ms com água e 6,567 ms com água oculta. Não é uma comparação isolada entre shaders, pois a geometria da paisagem mudou. O cenário continua estilizado e não reproduz o detalhe fotográfico das referências.

### Pôr do sol

O sol foi colocado 9° acima do horizonte, na direção do oceano (+X e -Z do mapa), com azimute local definido pela rotação Y de 135°. Não é uma orientação geográfica de uma praia específica. A direção usada pelo disco solar e pela aproximação de reflexo no mar vem de Sun.basis.z, oposta ao eixo -Z de emissão da luz. Assim, mover o sol na ferramenta mantém céu, iluminação e reflexo alinhados.

A luz direta é dourada, com preenchimento levemente azulado nas sombras, névoa quente e nuvens de tons cobre. A água procedural permanece ativa. Seu reflexo de céu é uma aproximação por Fresnel e o brilho solar usa a mesma direção da luz. O teste visual confirma a direção sobre o oceano e a igualdade dos parâmetros entre luz, céu e água, além de capturar uma vista sunset, primeira e terceira pessoa e janela menor. A suíte passou.
A iluminação foi adiantada para o fim da tarde, antes do pôr do sol. O sol agora está a 21° acima do horizonte, mantendo a direção sobre o oceano. A luz ficou menos alaranjada, com maior preenchimento nas sombras e céu mais azul. A direção compartilhada entre luz, céu e reflexo foi preservada e a suíte visual passou.

### Contato entre participantes

O personagem usa máscara de colisão 3, detectando o mundo e os demais participantes, tanto aliados quanto adversários. O contato impede atravessar outro personagem usando move_and_slide. A implementação é de corpos de personagem sólidos, sem sistema adicional de impulso ou dano por contato. O teste kangaroo_actor_collision verifica aproximação, bloqueio físico reportado pelo motor e afastamento após contato para os dois times. A formação de até seis participantes continua separada na largada. As bandeiras da largada foram removidas do gerador costeiro e da cena regenerada.

### Colisão do conjunto montado

O volume entre participantes passou a usar cápsulas arredondadas para ancas, torso, cabeça, cavaleiro e cauda, em coordenadas coerentes com o rig. MountedContact gira com view_yaw. A forma de apoio contra o cenário continua separada para preservar a travessia dos apoios estreitos. O ator resolve primeiro o contato entre conjuntos montados e usa o deslocamento resultante para o movimento contra o cenário, sincronizando o contato depois. A máscara do corpo de apoio é 1, sem camada pública, e MountedContact usa camada/máscara 2.

O posicionamento inicial força a atualização do volume de contato após distribuir os participantes na largada, evitando sobreposição transitória no primeiro passo de física. Reset também sincroniza o corpo de contato. Os testes cobrem frente, traseira, lados e diagonais, três orientações iguais e duas combinações de orientação diferente, além de afastamento e simetria nas aproximações espelhadas. A suíte visual inclui mounted-colliders, uma captura local dos volumes sobre os modelos. Essas formas aproximam a pose base e não acompanham cada oscilação da animação ou membro individual. Não foi acrescentado impulso de empurrão nem dano por contato.

### Contato arcade entre participantes

A configuração ativa substitui as cápsulas anatômicas por uma única cápsula vertical em torno da massa principal de canguru e cavaleiro, com raio de 0,38 m, altura de 1,90 m e centro local (0, 0,95, -0,18). Cauda, cabeça avançada e membros não têm volumes independentes de contato. A aproximação direta ainda bloqueia, enquanto a superfície arredondada permite resvalar pelas laterais. O apoio contra o cenário permanece separado. Não há impulso artificial nem dano por contato.

O teste de colisão mantém as orientações e aproximações espelhadas, acrescentando cruzamentos de raspão pelos dois lados e bloqueio frontal sustentado. O collider é deliberadamente permissivo com as extremidades do modelo para favorecer o movimento arcade.

### Resposta direcional ao sair do repouso

A aceleração no chão agora resolve separadamente a velocidade na direção do comando e o componente lateral. Um resíduo lateral pequeno é eliminado pela aceleração terrestre, evitando uma curva inicial quando o jogador pressiona W quase parado. O giro gradual permanece no ar. O primeiro salto com velocidade inferior a 0,35 m/s segue a direção solicitada, usando a velocidade real mais o ganho normal de salto.

kangaroo_movement reproduz resíduos laterais positivos e negativos na configuração de movimento e verifica o deslocamento real do personagem, com e sem salto, em duas orientações da câmera e passando pelos dois corpos de física. Não altera o limite de velocidade nem acrescenta impulso lateral automático.
