# Baía dos piratas - protótipo

Cena: `scenes/pirate_bay.tscn`, aberta com **F6**. Fica fora do menu e do campeonato.

## Regras

- De 2 a 6 barcos, cada um por si, por 180 s. Vence quem tiver mais ouro no fim.
- **WASD** dirige, o mouse mira e o botão esquerdo atira. **2** a **6** mudam a quantidade de barcos, **R** recomeça e **Esc** pausa.
- Três tiros afundam um barco. Ele perde metade do ouro, que voa na direção de quem afundou, e volta 3 s depois na margem livre mais longe dos outros, protegido por 2 s ou até atirar.
- Cada baú vale 10. A partida começa com um por jogador, todos à mesma distância, e mais dois. Novos baús chegam a cada 18 s divididos pelo número de jogadores.
- No último minuto sobe o tesouro no centro, com 30 de ouro por jogador. Cada barco dentro do anel recebe 3 a cada meio segundo. A pilha é sólida e serve de proteção.
- Bater em barco, pedra ou margem não tira vida.

O tamanho da baía acompanha a quantidade de jogadores. Largadas e pedras se repetem uma vez por jogador, então todas as largadas têm as mesmas distâncias.

## Resultados medidos

Partidas só entre bots, 40 por quantidade, com os mesmos bots nas regras antigas e nas novas. Mostram equilíbrio e ritmo, não se é divertido.

| Jogadores | Ouro por barco (antes → agora) | Afundamentos por barco | Acerto | Segundos entre encontros | Líder antes do tesouro que ainda vence |
| --- | --- | --- | --- | --- | --- |
| 2 | 166 → 100 | 4,2 → 5,1 | 35 → 39% | 6,1 → 3,8 | 38 → 58% |
| 3 | 107 → 96 | 5,9 → 5,7 | 38 → 40% | 4,0 → 3,4 | 48 → 38% |
| 4 | 97 → 95 | 6,4 → 6,3 | 39 → 41% | 3,5 → 2,9 | 30 → 35% |
| 5 | 80 → 96 | 6,9 → 6,4 | 39 → 42% | 3,0 → 2,9 | 23 → 38% |
| 6 | 67 → 91 | 7,5 → 6,7 | 42 → 44% | 2,8 → 2,9 | 25 → 20% |

- Estilos com 6 barcos (72 partidas, justo = 17%): careful 28%, collector 24%, camper 19%, hunter 10%, fighter 10%, harmless 10%. Quem briga o tempo todo ganha menos do que quem escolhe a hora.
- Com 2 barcos (24 partidas por par), `harmless` perde todas, e os outros estilos ficam entre 33% e 67%.
- Parado (`passive`): 4 de ouro e nenhuma vitória em 36 partidas.
- Desempenho na GTX 650 Ti, com 6 barcos e sem vsync, renderizado em 2880x1620: média de 127 FPS na partida, p95 de 14,4 ms e 6 a 7% dos quadros acima de 13,3 ms (75 Hz). Em 1280x720: 174 FPS e 1,8%. Falta medir em 1920x1080 real.

## Código

- `arena.gd`: regras, câmera e apresentação. Os valores de ajuste são `@export`.
- `bay.gd`: margem e pedras como círculos, iguais ao que aparece na tela.
- `boat.gd`: movimento e visual do barco. Recebe comandos (`throttle`, `steer`, `aim`, `trigger`), do jogador ou do bot.
- `bot.gd`: cinco estilos. `harmless` e `passive` existem só para comparação.
- `scenery.gd` e `effects.gd`: luz, mar, mapa e um conjunto fixo de efeitos.
- `pirate_hud.gd`: HUD com contorno.

Tudo fica em `scripts/prototypes/pirates/`. `step()` avança a partida sem depender da tela e `match_report()` informa o resultado.

## Mapa

`tools/build_pirate_bay.gd` gera `assets/environment/pirate_bay/`: um mapa (`bay_N.scn`) e uma profundidade do mar (`bed_N.res`) para cada quantidade de jogadores, além de pedras, barco, baú e tesouro. Árvores e mato vêm do Stylized Nature MegaKit, que é local e não está no Git.

Refazer depois de mudar pedras ou raios em `bay.gd`, ou os arquivos `tools/build_pirate_*.gd`:

```powershell
Godot --headless --path . --script res://tools/build_pirate_bay.gd
```

## Teste

```powershell
./tools/run_tests.ps1 -Headless -Tests pirates -TimeoutSeconds 300
```

Cobre as cinco baías, direção, tiro, recarga, afundamento, queda do ouro, volta, tesouro, troca de quantidade e partidas completas entre bots.
