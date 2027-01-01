# Multiplayer privado de playtest

O menu principal oferece **Create Room**, **Join Room** e **Offline Practice**.

## Com amigos, pela Steam

1. Todos abrem a Steam, cada um na própria conta, e usam a mesma versão do jogo no Windows. O teste usa o Spacewar (App ID 480), o aplicativo público de testes da Valve, então a Steam mostra "Spacewar" como jogo aberto.
2. O anfitrião escolhe **Create Room** e envia o código de seis caracteres.
3. Os amigos escolhem **Join Room** e digitam o código. Não é preciso informar endereço nem abrir portas no roteador.

Com a Steam fechada, o formulário avisa e mantém o campo **Server** para jogar no mesmo PC ou na rede local. A Steam pode ser aberta depois, basta reabrir o formulário. Quando o anfitrião sai de uma sala da Steam, ela termina para todos.

## Lobby e sorteio

- Cada pessoa recebe uma raia, uma cor fixa e um personagem aleatório. Todos marcam **Ready**, inclusive o anfitrião. **Start** só aparece para o anfitrião, com pelo menos duas pessoas e todas prontas.
- O servidor sorteia o país e envia a mesma semente a todos. Um campeonato passa uma vez por cada país; o seguinte começa zerado. A Austrália alterna entre Outback e Circuit.
- Depois do sorteio, todos veem as instruções do minigame, com a partida parada. Cada um vê **Loading...** até o próprio mapa ficar pronto. Ela só começa quando cada um marca **Ready**, sem limite de tempo, e a marca pode ser retirada. O servidor guarda as confirmações (`mark_briefed`, `show_briefed`). A rua e as facas têm uma contagem `3, 2, 1` antes de começar (`count_down`); as outras usam a própria.
- Todas as modalidades são cada um por si, sem bots, com a cor do lobby.
- Esc abre o menu individual durante as instruções e a partida. O anfitrião pode voltar ao lobby pelo menu; uma partida interrompida não dá pontos e o país volta ao sorteio.

## Quem sai ou cai

- A partida continua sem essa pessoa: o personagem é retirado (`player_left`, `vacate`) e ela não pontua naquela partida. Nas corridas ninguém a espera; nas facas e na Índia ela conta como eliminada, sem dar pontos pela eliminação. Nas instruções, basta o **Ready** de quem ficou.
- Se sobrar só uma pessoa, ela volta ao lobby e o país volta ao sorteio. Se a partida já terminou, os pontos e o ranking aparecem normalmente.
- Quem entra com o código durante uma partida espera no menu e vai para o lobby quando ela terminar. Quem já estava no campeonato recupera os pontos e, se ainda estiverem livres, a cor e o personagem. O servidor reconhece a mesma cópia do jogo ou, se ela foi reaberta, o mesmo nome.
- `Reconnect` aparece no aviso de queda e, por até uma hora, no menu principal, mesmo se o jogo tiver sido fechado (`user://last_room.dat`). Sair pelo menu ou a sala deixar de existir apaga esse registro.
- Uma queda sem aviso é percebida depois de 10 segundos de silêncio (`SILENCE_LIMIT`). Até lá o personagem fica parado. Enquanto um mapa ou o lobby carrega, o limite vai até 30 segundos (`PATIENCE`), para não derrubar um PC lento.

## Pontos e ranking

Ao fim da partida a sala avança sozinha: letreiro, pontos do minigame, ranking no lobby e, depois de cada país ter saído uma vez, o campeão. O servidor calcula tudo em `scripts/multiplayer/championship.gd`.

- A colocação vale 10, 7, 5, 3, 2 e 1 pontos. Empatados no minigame ganham os mesmos pontos.
- **Corridas** (rua e cangurus): ordem de chegada. Quem não termina fica atrás, pela distância, com metade dos pontos, arredondada para baixo. As raias dos cangurus são sorteadas a cada corrida, todas à mesma distância da primeira plataforma.
- **Metrô:** 1 por foto. Quem é pego mantém as fotos; quem chega ao fim sem ser pego ganha 2, se tirou ao menos uma.
- **Índia:** 1 por coração tirado, 1 por eliminar e 2 para o último de pé. Dura até 4 minutos.
- **Facas:** 1 por vida tirada, 2 por eliminar e 3 para o último de pé. Duram até 3 minutos.
- Nas facas, na Índia e no metrô, quem não pontua ganha 0 no campeonato. Nas facas e na Índia, desempata quem sobreviveu mais.
- Empate no campeonato: mais primeiros lugares e, depois, a melhor colocação na última partida.

Cada arena oferece `match_report()`, `match_state()`, `apply_match_state()` e `finish_replica()`; `finished` indica o fim da partida.
## Mesmo PC e rede local, sem Steam

1. Abra o projeto na Godot 4.7.2 e execute F5.
2. Em **Create Room**, mantenha `127.0.0.1` no campo **Server**. O jogo inicia um servidor Godot separado, em modo headless.
3. Na outra instância, escolha **Join Room**. Use `127.0.0.1` no mesmo PC ou o endereço IPv4 local do anfitrião em outro computador, e digite o código.

A porta padrão é UDP `27820`. Para outro endereço ou porta, o campo aceita `hostname:porta`. O servidor local termina com o jogo que o iniciou.

## Servidor dedicado

Configure `network/room_server_address` em `project.godot` antes de distribuir a build, ou use a variável de ambiente `STEREOTYPE_SERVER` em cada cliente. Um endereço que não seja local tem prioridade sobre a Steam. A porta UDP precisa estar acessível pela rede.

```powershell
& $env:GODOT_BIN --headless --path . -- --room-server --port=27820
```

O processo registra `ROOM_SERVER_READY: 27820` quando está escutando. Cada processo mantém uma sala de até seis participantes, e o código é descartado quando a última pessoa sai. Nesse modo o anfitrião pode mudar durante a sessão.

## Implementação

- `scripts/multiplayer/room.gd` gerencia ENet, código, membros, seleção, handshake de carregamento, comandos e troca de mapas. `scenes/multiplayer.tscn` é a entrada do jogo.
- `scripts/multiplayer/steam_link.gd` cria e procura a sala na Steam e transporta os pacotes ENet entre os PCs. O anfitrião mantém o servidor local como autoridade; cada convidado se conecta a uma porta do próprio PC, ligada a esse servidor. Assim, Steam, rede local e servidor dedicado usam o mesmo código de partida.
- `addons/godotsteam` contém a GDExtension GodotSteam 4.24, somente com os binários de 64 bits do Windows e do Linux. Para gerar o jogo, ver [EXPORT.md](EXPORT.md).
- `scripts/multiplayer/network_match.gd` instancia as arenas existentes com o slot adequado, executa a simulação no servidor e replica o estado para apresentação. Os clientes enviam intenções de movimento e ações; a autoridade resolve saúde, munição, projéteis, fotos, pegadas, colisões, tráfego, checkpoints e resultados.
- `scripts/multiplayer/knife_sync.gd` replica as facas: comandos, golpes, vida e câmera em primeira pessoa.
- O transporte usa comandos/eventos confiáveis e snapshots transientes comprimidos, divididos em mensagens pequenas. Os personagens e veículos remotos interpolam posições entre atualizações. Os clientes usam a câmera do próprio participante. A simulação offline continua nas cenas originais.
- A mira de foco do metrô acompanha o tempo de pressão local, e o servidor continua validando a captura. A primeira versão não utiliza previsão de movimento local nem compensação de colisões por latência. A qualidade das ações de precisão deve ser avaliada em sessões reais fora da rede local.

## Testes

```powershell
./tools/run_tests.ps1 -Headless -Tests championship,briefing,multiplayer,knife_online,steam_link,smoke,teams,subway,street_push,kangaroo_movement
./tests/network_rooms.ps1
./tests/network_rooms.ps1 -Return
./tests/network_rooms.ps1 -Freeze
```

O segundo comando usa um servidor e dois clientes em processos separados, cria a sala por código, joga um campeonato completo com partidas curtas e verifica o Ready, o sorteio, o movimento remoto, os pontos e o ranking. O teste `steam_link` usa uma Steam simulada com perda de pacotes; a Steam real exige duas contas em dois PCs. O teste `--script tests/fixtures/local_room.gd` verifica a criação automática de uma sala no PC. Também é possível renderizar as telas de menu e lobby com `--script tests/fixtures/multiplayer_ui.gd` e revisar as capturas locais.
