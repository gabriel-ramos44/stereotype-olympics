# Fábrica de falsificados

Protótipo em `scenes/factory_floor.tscn`, fora do menu. De 2 a 6 participantes, cada um por si, 8 rodadas. A piada é com os produtos falsos. Não citar países, não usar escrita de outro idioma como enfeite e não fazer graça com pobreza ou trabalhadores.

## Regras

- **Portões fechados, 15 s:** pegar três peças da própria esteira e colocá-las na máquina enche uma caixa. Peça errada trava a própria máquina; peça arremessada trava a de um rival. Segurar o botão por 1 s destrava e protege por 4 s.
- **Portões abertos, 15 s:** levar até três caixas, de qualquer pilha, para a plataforma central. Mais caixas deixam o jogador mais lento (3,0, 2,2 e 1,5 m/s). Um empurrão derruba todas.
- Só caixas carregadas pontuam. A última rodada vale o dobro. O que sobra volta à pilha de origem.
- Com 2 ou 3 jogadores caem caixas brancas sem dono: três em um único ponto com 2, uma em cada ponto com 3.
- Todas as estações têm as mesmas distâncias, peças e pedidos. Raio do piso: 7,0 m (2 e 3), 7,5 m (4), 8,0 m (5) e 8,5 m (6).

Controles: WASD, botão direito pega ou coloca, botão esquerdo empurra, arremessa ou solta. Teclas 2 a 6 mudam o número de jogadores, J liga ou desliga o arremesso e R reinicia.

## Resultados medidos

Partidas só com bots, feitas no ajuste das regras, antes da arte. Não substituem teste com pessoas.

| Jogadores | Pontos por jogador | Caixas feitas | Pontos com caixas de rivais | Diferença entre o primeiro e o último |
| --- | --- | --- | --- | --- |
| 2 | 44,9 | 28,9 | 0% | 2,3 |
| 3 | 41,0 | 28,4 | 2% | 3,7 |
| 4 | 33,5 | 29,6 | 22% | 6,9 |
| 5 | 32,9 | 29,1 | 63% | 10,9 |
| 6 | 32,8 | 29,2 | 84% | 7,9 |

Nesses testes todos os bots tinham a mesma habilidade. Com 6, a média por lugar ficou entre 32,0 e 33,5 pontos.

## Estrutura

| Arquivo em `scripts/prototypes/factory/` | Função |
| --- | --- |
| `arena.gd`, `station.gd`, `worker.gd`, `bot.gd` | Regras, estado, personagem e bots |
| `layout.gd` | Distâncias e toda a colisão do piso |
| `hall.gd` | Galpão, grades, pintura do piso, cartazes e luz, sem colisão |
| `station_art.gd`, `crane.gd`, `effects.gd` | Estação, plataforma com guindaste e efeitos |
| `kit.gd` | Modelos e materiais compartilhados |
| `factory_hud.gd` | Indicadores da partida |

- O galpão gira com a câmera. Por isso há uma composição para cada número de jogadores, igual para qualquer lugar. `WALL_Z`, `SIDE_X` e `CORNERS` definem as posições.
- Os cinco produtos são tênis, celular, bolsa, relógio e óculos. Eles sempre ficam de frente para a câmera. Os ícones do pedido são gerados dos mesmos modelos.
- A lâmpada da máquina é verde quando pronta, azul com bolha quando protegida e vermelha quando travada. A máquina travada mostra também sucata, placa de aviso e borda vermelha no piso.
- O cenário usa menos saturação que a área de jogo (`quiet` em `factory_solid.gdshader`).
- O gancho se solta enquanto os portões estão abertos, para não cobrir ninguém.

## Reconstruir

As malhas e os mapas de sombra ficam em `assets/environment/factory/` e saem destes comandos, nesta ordem:

```
--headless --path . --script tools/build_factory_art.gd
--path . --script tools/build_factory_icons.gd
```

O segundo precisa de renderização. Com `-- quick`, o primeiro não refaz as sombras do piso. Refazer as sombras depois de mudar qualquer posição em `hall.gd`.

## Testar

```powershell
./tools/run_tests.ps1 -Headless -Tests factory -TimeoutSeconds 300
```

O teste cobre regras, distâncias e partidas completas de bots. A aparência precisa de capturas com 2 a 6 jogadores, portões fechados e abertos, e o jogador local em mais de um lugar (`set_meta("local_slot", n)` antes de adicionar a cena).
