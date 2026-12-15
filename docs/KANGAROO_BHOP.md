# Kangaroo bhop — laboratório de física

Abrir `scenes/kangaroo_bhop.tscn` e executar com F6. Apenas uma plataforma plana de 300 × 300 m, sem pista, combate, resultado ou HUD permanente. WASD move relativo à câmera; mouse orienta; segurar Espaço ativa auto-bhop; R reinicia; Esc libera o cursor e clique recaptura. Ao cair da plataforma, o participante retorna ao centro sem velocidade. Soltar o cursor suspende os comandos, mas mantém a simulação física.

## Perfil inicial

Perfil configurável inspirado em servidores dedicados de CS:Source, não uma reprodução certificada de um servidor específico. `bhop_settings.gd` guarda parâmetros em unidades Source, convertidas por 0,0254 m/unidade:

| Parâmetro | Valor |
|---|---:|
| Max speed de comando | 250 u/s |
| Ground accelerate | 5 |
| Air accelerate | 1000 |
| Air wish speed cap | 30 u/s |
| Friction | 4 |
| Stop speed | 75 u/s |
| Gravity | 800 u/s² |
| Jump impulse | 301,993377 u/s |
| Max fall speed | 3500 u/s |
| Tick rate | 100 Hz |

O salto ocorre antes do atrito: segurar Espaço preserva a velocidade horizontal nas aterrissagens. Não há penalidade de stamina, redução por saltos sucessivos, autostrafe ou limite horizontal total. A aceleração aérea limita a projeção da velocidade na direção desejada a 30 u/s; a magnitude da aceleração usa o wishspeed não limitado, preservando o comportamento clássico do Source. Girar a câmera sozinho não gira a velocidade. Gravidade é dividida em duas metades por passo; não há arrasto aéreo.

Referência de comportamento: [Valve Source SDK movement](https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/game/shared/gamemovement.cpp). Implementação própria em GDScript; nenhum código ou dependência do BHop3D foi incorporado. O SDK público serve de referência para o modelo de movimento; CS:S e plugins de servidores podem divergir.

Colisão usa uma caixa de 32 × 32 × 72 unidades e `CharacterBody3D.move_and_slide`. Não implementa o solver de planos, step movement ou surf do Source. Paridade em escadas, rampas e quinas não é garantida. O sandbox define 100 ticks durante sua execução e restaura o valor anterior ao sair, sem alterar `project.godot` ou os outros minigames. Alterar `physics_tick_rate` permite comparar perfis de servidor.

## Organização

- `bhop_sandbox.gd`: entrada, câmera, registro `actors`, reset e tick rate. `team_size` aceita 1–3, padrão 1; participantes adicionais ficam parados para teste, sem IA ou regras de vitória.
- `bhop_actor.gd`: salto, integração, aceleração e colisão.
- `bhop_settings.gd`: configuração e cálculos horizontais.
- `kangaroo_visual.gd`: montaria estática e pose sentada, independentes da física. Sem rig/animação nova; a malha de piso embutida no asset fica oculta.

Asset kangaroo por **jetsu**, [modelo original](https://sketchfab.com/3d-models/kangaroo-47df3b3f885a4c6c97b6044f7507d5b1), licença [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Apresentação normalizada em escala e sem piso original. Créditos de distribuição devem preservar essa atribuição.

## Verificação

### Movimento conjunto

`mounted_motion.gd` anima um pivô visual compartilhado pelo animal e cavaleiro: cadência pelo deslocamento no chão, inclinação pela velocidade vertical, extensão breve no impulso e compressão ao aterrissar. Os sinais tipados de salto, pouso e reset alimentam a apresentação. A física, cápsula e câmera não recebem esses deslocamentos.

`kangaroo_rig.gd` monta um Skeleton3D de 20 ossos e Skin, preservando o GLB original. A malha preparada é compartilhada entre participantes; poses ficam por instância. Os pesos são restritos por regiões anatômicas, com cabeça/orelhas rígidas. Pernas traseiras se movem em conjunto no chão e recolhem no ar; braços e cauda acompanham com amplitudes menores. Coluna/pescoço permanecem na pose base para preservar assento e palmas, enquanto o pivô comum move também o cavaleiro. Reset limpa ambos. É um rig procedural inicial com pesos aproximados, não um trabalho de pintura manual em DCC.

O ciclo aéreo usa a velocidade vertical normalizada para passar de extensão a recolhimento e voltar a alcançar o chão antes de pousar. O ciclo terrestre tem flexão sincronizada dos joelhos e oscilação vertical mais marcada, com cadência limitada em velocidades altas. O cavaleiro inclina coluna/cabeça com impulso e impacto; IK dos braços conserva os pontos de contato ajustados, sem recalcular interseções de malha por frame. Uma aterrissagem seguida imediatamente de outro salto preserva a resposta curta de impacto. `tests/bhop-jump-sequence.png` mostra seis frames reais consecutivos com câmera de perfil; arquivo local, não versionado.

A referência GIF fornecida pelo usuário orienta a versão seguinte: corpo inclinado para frente, tornozelos atrás no impulso, recuperação e alcance frontal no pouso. Alvos de tornozelo passam por cinco poses suavizadas; IK de duas articulações preserva comprimentos, com mistura parcial para limitar deformações dos pesos aproximados. A raiz da cauda tem transição contínua com a bacia. O resultado continua sendo uma aproximação procedural da referência 2D, sem modificar o tempo/altura do salto físico.

`./tools/run_tests.ps1 -Tests bhop -Headless` verifica aceleração/deslocamento, frenagem, saltos repetidos reais, altura, conservação de impulso, ganho por strafe, projeção aérea e colisão com parede em um registro 3v3. A comparação final de sensação com um servidor CS:S específico ainda exige conhecer suas cvars e tick rate.

`./tools/run_tests.ps1 -Tests bhop_visual` verifica a cena com renderização, salto e janela menor, salvando capturas locais ignoradas pelo Git.
