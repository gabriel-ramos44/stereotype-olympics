# Multiplayer privado de playtest

O menu principal oferece **Create Room**, **Join Room** e **Offline Practice**. O laboratório da faca continua disponível em sua cena de teste separada e ainda não entra no sorteio online.

## Com amigos, pela Steam

1. Todos abrem a Steam, cada um na própria conta, e usam a mesma versão do jogo no Windows. O teste usa o Spacewar (App ID 480), o aplicativo público de testes da Valve, então a Steam mostra "Spacewar" como jogo aberto.
2. O anfitrião escolhe **Create Room** e envia o código de seis caracteres.
3. Os amigos escolhem **Join Room** e digitam o código. Não é preciso informar endereço nem abrir portas no roteador.

Com a Steam fechada, o formulário avisa e mantém o campo **Server** para jogar no mesmo PC ou na rede local. A Steam pode ser aberta depois, basta reabrir o formulário. Quando o anfitrião sai de uma sala da Steam, ela termina para todos.

## Lobby e sorteio

- Cada pessoa recebe uma raia, uma cor fixa e um personagem aleatório. Todos marcam **Ready**, inclusive o anfitrião. **Start** só aparece para o anfitrião, com pelo menos duas pessoas e todas prontas.
- O servidor sorteia o país e envia a mesma semente a todos. Os países não se repetem até que todos tenham saído. A Austrália alterna entre Outback e Circuit.
- Só a Índia tem equipes, e um bot completa a equipe menor. Nas outras modalidades é cada um por si, sem bots, com a cor do lobby.
- Esc abre o menu individual durante a partida. O anfitrião pode voltar ao lobby pelo menu ou pela tela de resultado. As arenas de canguru são percursos livres com checkpoints, como nas cenas de prática.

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

O processo registra `ROOM_SERVER_READY: 27820` quando está escutando. Cada processo mantém uma sala de até seis participantes, e o código é descartado quando a última pessoa sai. Nesse modo o anfitrião pode mudar durante a sessão. Desconexões durante a partida devolvem os demais ao lobby.

## Implementação

- `scripts/multiplayer/room.gd` gerencia ENet, código, membros, seleção, handshake de carregamento, comandos e troca de mapas. `scenes/multiplayer.tscn` é a entrada do jogo.
- `scripts/multiplayer/steam_link.gd` cria e procura a sala na Steam e transporta os pacotes ENet entre os PCs. O anfitrião mantém o servidor local como autoridade; cada convidado se conecta a uma porta do próprio PC, ligada a esse servidor. Assim, Steam, rede local e servidor dedicado usam o mesmo código de partida.
- `addons/godotsteam` contém a GDExtension GodotSteam 4.24, somente com os binários do Windows de 64 bits.
- `scripts/multiplayer/network_match.gd` instancia as arenas existentes com o slot adequado, executa a simulação no servidor e replica o estado para apresentação. Os clientes enviam intenções de movimento e ações; a autoridade resolve saúde, munição, projéteis, fotos, pegadas, colisões, tráfego, checkpoints e resultados.
- O transporte usa comandos/eventos confiáveis e snapshots transientes comprimidos, divididos em mensagens pequenas. Os personagens e veículos remotos interpolam posições entre atualizações. Os clientes usam a câmera do próprio participante. A simulação offline continua nas cenas originais.
- A mira de foco do metrô acompanha o tempo de pressão local, e o servidor continua validando a captura. A primeira versão não utiliza previsão de movimento local nem compensação de colisões por latência. A qualidade das ações de precisão deve ser avaliada em sessões reais fora da rede local.

## Testes

```powershell
./tools/run_tests.ps1 -Headless -Tests multiplayer,steam_link,smoke,teams,subway,street_push,kangaroo_movement
./tests/network_rooms.ps1
```

O segundo comando usa um servidor e dois clientes em processos separados, cria a sala por código, joga cinco partidas sorteadas e verifica o Ready, a ordem do sorteio e o movimento remoto. O teste `steam_link` usa uma Steam simulada com perda de pacotes; a Steam real exige duas contas em dois PCs. O teste `--script tests/fixtures/local_room.gd` verifica a criação automática de uma sala no PC. Também é possível renderizar as telas de menu e lobby com `--script tests/fixtures/multiplayer_ui.gd` e revisar as capturas locais.
