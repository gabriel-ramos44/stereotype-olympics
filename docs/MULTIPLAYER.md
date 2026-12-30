# Multiplayer privado de playtest

O menu principal oferece **Create Room**, **Join Room** e **Offline Practice**. As partidas de Candid Commute, Índia, Kangaroo Outback, Kangaroo Circuit e Street Crossing compartilham a infraestrutura. O laboratório da faca continua disponível em sua cena de teste separada.

## Teste neste PC e na rede local

1. Abra o projeto na Godot 4.7.2 e execute F5.
2. Selecione **Create Room**. Digite um apelido e mantenha `127.0.0.1` no campo **Server address**. Confirme em **Create Room**. Caso a porta ainda esteja disponível, o jogo inicia um servidor Godot separado em modo headless.
3. Copie o código de seis caracteres. Abra outra instância do jogo, ou envie a mesma versão do jogo a um amigo na rede local.
4. Na outra instância, selecione **Join Room**. Indique o endereço do servidor (`127.0.0.1` no mesmo PC, ou o endereço IPv4 local do PC hospedeiro em outro computador), digite um apelido e o código e confirme em **Join Room**.
5. O anfitrião seleciona o mapa, o tamanho das equipes e se deseja completar lugares vazios com bots nas modalidades que têm IA. Jogadores humanos ocupam equipes alternadamente, até seis participantes. Inicie com **Start Game**.
6. Esc abre o menu individual durante a partida. O anfitrião pode voltar ao lobby pelo menu ou pela tela de resultado e selecionar outro mapa usando o mesmo código. As arenas de canguru são percursos livres com checkpoints, como nas cenas de prática.

A porta padrão do servidor é UDP `27820`. Para outro endereço ou porta, o campo aceita `hostname:porta`. O computador que recebe conexões precisa estar acessível pela rede. O processo local iniciado pelo menu termina quando o aplicativo que o iniciou é encerrado.

## Amigos em outras redes

Execute um servidor dedicado Godot com o projeto e seus recursos importados, usando um endereço público acessível pelos jogadores. O código identifica a sala nesse servidor. Configure a propriedade `network/room_server_address` em `project.godot` antes de distribuir a mesma build, ou use a variável de ambiente `STEREOTYPE_SERVER` em cada cliente. Assim, o endereço já estará preenchido no menu e os amigos digitarão apenas o apelido e o código.

Execute o comando abaixo no servidor.

```sh
godot --headless --path /caminho/do/projeto -- --room-server --port=27820
```

No Windows, execute o comando abaixo com o executável console da Godot.

```powershell
& $env:GODOT_BIN --headless --path . -- --room-server --port=27820
```

O processo registra `ROOM_SERVER_READY: 27820` quando está escutando. A porta UDP precisa estar disponível na rede do servidor. Em um PC doméstico, o hospedeiro pode precisar de encaminhamento de porta ou de uma rede privada compartilhada. Uma máquina com endereço público elimina essa etapa para os clientes.

Esta versão oferece uma sala privada simultânea por processo e capacidade de até seis participantes, suficiente para uma sessão interna de playtest. O código é descartado quando a última pessoa sai. O proprietário pode mudar durante a sessão; desconexões durante a partida retornam todos os membros conectados ao lobby. A hospedagem pública é uma etapa operacional separada.

## Implementação

- `scripts/multiplayer/room.gd` gerencia ENet, código, membros, seleção, handshake de carregamento, comandos e troca de mapas. `scenes/multiplayer.tscn` é a entrada do jogo.
- `scripts/multiplayer/network_match.gd` instancia as arenas existentes com o slot adequado, executa a simulação no servidor e replica o estado para apresentação. Os clientes enviam intenções de movimento e ações; a autoridade resolve saúde, munição, projéteis, fotos, pegadas, colisões, tráfego, checkpoints e resultados.
- O transporte usa comandos/eventos confiáveis e snapshots transientes comprimidos, divididos em mensagens pequenas. Os personagens e veículos remotos interpolam posições entre atualizações. Os clientes usam a câmera do próprio participante. A simulação offline continua nas cenas originais.
- A mira de foco do metrô acompanha o tempo de pressão local, e o servidor continua validando a captura. A primeira versão não utiliza previsão de movimento local nem compensação de colisões por latência. A qualidade das ações de precisão deve ser avaliada em sessões reais fora da rede local.

## Testes

```powershell
./tools/run_tests.ps1 -Headless -Tests multiplayer,smoke,teams,subway,street_push,kangaroo_movement
./tests/network_rooms.ps1
```

O segundo comando usa um servidor e dois clientes em processos separados, cria a sala por código, visita os cinco mapas e verifica o movimento remoto. O teste `--script tests/fixtures/local_room.gd` verifica a criação automática de uma sala no PC. Também é possível renderizar as telas de menu e lobby com `--script tests/fixtures/multiplayer_ui.gd` e revisar as capturas locais.
