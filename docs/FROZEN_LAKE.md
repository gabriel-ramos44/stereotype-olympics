# Lago congelado

Protótipo "On the Rocks" em `scenes/frozen_lake.tscn`, aberto com **F6**, fora do menu. De 2 a 6 participantes, cada um por si, 5 rodadas. A piada é que todos tratam o lago congelado como um dia de praia. Não citar países, não usar escrita de outro idioma como enfeite e não fazer graça com guerra, pobreza ou embriaguez.

## Regras

- Andar nunca quebra o gelo. Derramar vodca molha a placa sob os pés, e uma garrafa cheia molha 12. A garrafa arremessada, com alcance de 6,5 m, molha até 3.
- A placa molhada derrete em 1 s. Quando um corte separa o gelo, tudo que ficou fora do pedaço maior treme por 1 s e afunda com quem estiver em cima.
- O empurrão faz o rival escorregar e soltar a garrafa.
- Cada rodada começa com uma garrafa por jogador. Depois chegam outras, uma a uma, a cada 2 s, até haver uma por jogador vivo mais as de reserva: nenhuma com 2 participantes, uma com 3 e duas com 4 ou mais.
- O pulo vem desligado. Existe só para comparação (`jump_enabled`).
- O urso corre aos 45 s, por um caminho avisado 2 s antes, molha as placas por onde passa e joga para o lado quem estiver perto. Depois volta em intervalos cada vez menores.
- Quem cai recebe um ponto por jogador que já tinha caído. O último recebe um ponto por participante.
- Meia profundidade da ilha: 6,2 m (2), 6,7 (3), 7,1 (4), 7,8 (5) e 8,4 (6). A meia largura é 1,55 vez maior.

Controles: WASD, botão direito derrama, botão esquerdo arremessa ou, sem garrafa, empurra. Teclas 2 a 6 mudam o número de jogadores, J liga ou desliga o pulo e R reinicia.

## Resultados medidos

GTX 650 Ti, 6 bots, sem vsync, renderizado em 2880x1620, com outros programas abertos:

| Trecho | Média | p95 | p99 |
| --- | --- | --- | --- |
| Primeiros 8 s, 4 medições | 175 a 177 FPS | 10,8 a 10,9 ms | 13,7 a 14,8 ms |
| 40 s seguintes, 3 medições | 187 a 189 FPS | 9,5 a 10,5 ms | 12,7 a 12,8 ms |

O p99 dos primeiros 8 s fica acima da meta de 13,3 ms. No protótipo sem arte, medido em seguida, os mesmos trechos deram 233 e 250 FPS, com p99 de 12,4 e 11,4 ms.

Os quadros lentos coincidem com o uso da placa de vídeo pelo aplicativo OpenCode, aberto durante as medições. Em duas medições de 7 s, 131 dos 133 quadros lentos (mais de 3 ms acima da mediana) ocorreram junto de um pulso dele. Longe dos pulsos, o p99 foi de 6,7 e 6,9 ms. Uma cena quase vazia tem os mesmos picos. Falta medir com o aplicativo fechado.

## Estrutura

| Arquivo em `scripts/prototypes/lake/` | Função |
| --- | --- |
| `arena.gd`, `ice.gd`, `skater.gd`, `bot.gd` | Regras, placas, personagem e bots |
| `ice_art.gd`, `lake_ice.gdshader`, `lake_slush.gdshader`, `plates.gdshaderinc` | Aparência das placas e do gelo solto na borda |
| `scenery.gd`, `lake_water.gdshader`, `lake_shore.gdshader` | Luz, água, margem e objetos, sem colisão |
| `bear.gd` | Urso visível. A posição e o alcance são da arena |
| `effects.gd` | Efeitos, criados uma vez e reutilizados |
| `props.gd`, `lake_solid.gdshader` | Garrafa, chapéu provisório e material dos modelos |
| `lake_hud.gd` | Indicadores da partida |

- A ilha é uma malha só. O estado de cada placa é um pixel de uma textura, enviada apenas quando algo muda.
- As placas seguem o contorno das regras, com uma fresta e lascas nas bordas.
- Os estados diferem também pelo desenho: poça pequena, poça inteira com rachaduras, gelo fino com as rachaduras abertas, gelo cinza-azulado alagado com borda piscando (solta) e patas sobre laranja (caminho do urso). As patas somem quando a rodada acaba, sem mudar a lista das regras.
- O urso sai da água antes do gelo e mergulha depois dele, para não atravessar a praia.
- O cenário usa menos saturação (`quiet`) e fica nos cantos. `CORNERS` define as posições para todos os tamanhos.
- Os efeitos têm gerador de números próprio. O da arena decide a partida e não pode ser usado por eles.

## Reconstruir

Os modelos, o urso, a margem e as sombras ficam em `assets/environment/frozen_lake/`. Tudo é gerado, sem depender de packs:

```
--headless --path . --script tools/build_lake_art.gd
```

Com `-- quick`, a margem e suas sombras não são refeitas. Refazer a margem depois de mudar posições em `scenery.gd` ou `RADII` em `arena.gd`. O construtor usa `tools/build_factory_forge.gd`, da fábrica.

## Testar

```powershell
./tools/run_tests.ps1 -Headless -Tests lake -TimeoutSeconds 280
```

O teste cobre placas, cortes, arremesso, empurrão, urso, pontos e partidas completas de bots. A aparência precisa de capturas com 2 a 6 jogadores, todos os estados das placas e o urso em movimento.
