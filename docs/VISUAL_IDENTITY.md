# Stereotype Olympics — identidade visual

**Etapa atual** — primeira versão na Godot. A abertura usa logo independente, estádio 3D, animações do modelo compartilhado e seleção em coral escuro. Os formulários, a prática, a sala e os cartões internos já usam o tema. Os detalhes abaixo são metas de design. Para o comportamento implementado, consultar as [diretrizes de interface](UI_GUIDELINES.md) e o [fluxo multiplayer](MULTIPLAYER.md).

![Menu de referência com logo em forma de adesivo, atletas se alongando no estádio e seleção coral à esquerda](visual/menu-concept.png)

## O que faz a tela funcionar

O humor vem dos atletas se preparando com toda a seriedade para competir de terno, corrente ou chinelos. O estádio ocupa a tela inteira. A marca tem letras irregulares e contorno creme. As opções seguem uma ordem rígida, com apenas um triângulo e uma faixa coral indicando a escolha.

Levar essa combinação para o jogo inteiro com três níveis de presença visual.

1. **Abertura e seleção** — o elenco e o lugar apresentam o jogo. Reservar o logo completo para a abertura. Nas demais telas, o nome da modalidade ou da sala assume a hierarquia.
2. **Preparação, pausa e resultado** — a arena permanece reconhecível. Uma superfície creme compacta sobre a cena escurecida organiza a leitura. Manter o personagem ou o acontecimento importante à vista sempre que o enquadramento permitir.
3. **Partida** — retirar a marca, a decoração e a navegação. A identidade aparece nas formas, cores e respostas dos poucos indicadores necessários.

## Composição e materiais

| Elemento | Proposta para o primeiro protótipo em 1280 × 720 |
| --- | --- |
| Estádio | Câmera fixa, pista em primeiro plano, arquibancada à direita e céu livre atrás da marca. Deslocar bandeirolas e público para fora das áreas de leitura. Usar o elenco real com poses de aquecimento distintas. |
| Marca | Área aproximada de 590 × 240 px a partir de (40, 24). Letras azul profundo e amarelo, recorte creme, três pinceladas. Produzir arte isolada com transparência e bordas limpas. |
| Menu | Começar perto de (48, 290). Três linhas de 68–72 px. Reservar espaço para o triângulo em todas as linhas para o texto ficar imóvel ao mudar o foco. Uma faixa quase reta, com raio pequeno e sombra curta. |
| Tipografia | Testar uma grotesca geométrica pesada nas opções, 40–46 px, e títulos internos de 44–56 px. Corpo de 18–22 px com peso médio. Comparar com as fontes locais e verificar licença, acentos e leitura de códigos como O/0 e I/1 antes de distribuir. |
| Legibilidade | Primeiro ajustar luz, contraste do cenário e enquadramento. Se necessário, clarear localmente o fundo atrás da lista com uma transição suave. Evitar contornar cada palavra. |
| Formatos | Margem mínima de 24 px na resolução de referência. Em telas estreitas, reduzir a marca e reenquadrar o elenco antes de reduzir texto. Em telas largas, expandir o cenário. Nunca esticar a marca. |

O mockup é referência de composição. Usar elementos separados na engine para que câmera, texto, foco e personagens possam mudar independentemente. Reutilizar modelos, skins, expressões e animações disponíveis. Se faltar uma pose, testar com uma animação existente antes de encomendar outra.

### Cor e estados

Preservar o creme `#FFF5E6`, o azul `#192C46`, o coral `#FF6554`, o teal `#16877F` e o amarelo `#FFD35A`. Reservar o amarelo para a marca e a celebração. Manter cores funcionais de força, acerto e erro.

O texto creme no coral atual tem contraste de 2,69:1 em cores planas. Testar na abertura o creme sobre coral escuro `#C73528` (4,90:1) e o azul sobre coral original (4,86:1). O segundo par já segue os botões internos. Conferir também os itens sem seleção sobre a cena em movimento.

| Estado | Resposta |
| --- | --- |
| Normal | Texto azul, sem caixa individual na lista. Campos editáveis têm rótulo persistente e linha de base. |
| Foco e ponteiro | Uma faixa e um triângulo acompanham a opção ativa. Ao alternar mouse e teclado, conservar uma única indicação. Em formulários, contorno azul identifica o campo em foco. |
| Pressionado | Recuo de 2 px e sombra reduzida. Aceitar a ação imediatamente. |
| Indisponível | Reduzir saturação, manter a leitura e retirar do percurso de foco. Exibir a causa quando for necessária para prosseguir. |
| Espera e erro | Reservar uma linha junto à ação. Evitar envio duplicado, preservar os dados válidos e devolver o foco ao campo que precisa de correção. |

Animar a seleção em 0,15 s e a troca de tela em até 0,25 s. Um som curto por mudança real de opção e outro ao confirmar. Evitar movimentos de câmera a cada toque. As poses e o som ambiente pertencem ao estádio e cessam ao entrar na partida.

## Fluxos e telas

| Tela | O que o jogador vê e faz |
| --- | --- |
| Abertura | `Create Room`, `Join Room`, `Offline Practice`. Seleção inicial em `Create Room`. Sem formulário sobre os atletas. |
| Criar ou entrar | A lista dá lugar ao formulário na mesma área. Mostrar `Nickname` e `Server address` com o endereço atual preenchido. Só ao entrar, pedir `Room code` de seis caracteres. Confirmar com a ação escolhida. Ao voltar, restaurar o foco. Preservar o aviso de playtest no fluxo online. |
| Prática | Substituir o logo pelo título de seleção. Listar as cinco entradas existentes e `Back`. Testar um pictograma por modalidade e distinguir os dois percursos do canguru pelo nome. Manter a navegação disponível enquanto a arte carrega. |
| Sala privada | Destacar código e `Copy Code` no topo. À esquerda, até seis nomes com indicação de anfitrião. À direita, modalidade, tamanho e bots. Em largura limitada, empilhar os grupos. Somente o anfitrião altera opções e vê `Start Game`. Convidados veem as escolhas e a espera. Manter `Leave Room` secundário e bots indisponíveis nos percursos de canguru. |
| Introdução e pausa local | Usar somente onde já existem. Título direto, instruções necessárias e uma ação forte. `Ready` antes de jogar e `Resume` ao pausar. Na Índia, testar o cartão à direita com `Restart` secundário e Esc junto à ação de retomar. |
| Menu online | `Online Room` identifica o menu individual. O mundo continua ativo. Preservar `Resume`, `Leave Room` e `Return to Lobby` exclusivo do anfitrião. |
| Resultado | Manter a cena, o resultado efetivo e a ação disponível. Em rede, o anfitrião pode voltar à sala e os demais aguardam. Na prática, respeitar o replay de cada cena. Não criar estatísticas ou recompensas. |

O fluxo de conexão mantém o servidor local, o endereço configurável e o protocolo existentes.

## Aplicação por modalidade

| Cena | Elemento que identifica a modalidade | O que preservar |
| --- | --- | --- |
| Índia | Corações, silhueta da munição e fita de força | Sem painel, com contorno azul-escuro, a 24 px das bordas: três corações locais e cinco posições de munição. Vazios em azul-acinzentado, recuperação só no zero. Fita curva abaixo dos pés a 75%, verde → amarelo → laranja → vermelho, só ao carregar e com saída suave. Sem trajetória ou dados do adversário. Ocultar HUD na pausa e no resultado. Amarelo apenas na vitória. |
| Candid Commute | Relógio e marcas de enquadramento fotográfico | Relógio central compacto, quatro arcos no corpo inteiro, janela verde e resposta breve de acerto ou erro. Preservar eliminação e fotos no resultado. |
| Street Crossing | Anel em quem a câmera segue e sinalização no cenário | Preservar câmera isométrica, chegada e área segura. Ajuda na introdução e pausa, vencedor e replay no resultado. |
| Kangaroo — Outback e Circuit | Mira de primeira pessoa, referências do percurso | Manter a pista livre, sem novo painel de recursos, introdução ou resultado. Conservar checkpoints e menu online existente. |
| Playground de empurrões | Mira discreta | Ajuda e bots antes da ação e na pausa. Sem placar ou resultado novo. |
| Knife Step | Elementos de combate próprios | Revisar instruções, pausa, indicações de golpe e reinício da partida. |

## Ordem de execução e critérios de aceite

1. **Provar a abertura na Godot.** Preparar logo separado, fonte, estádio simplificado e três atores reais. Testar a seleção nas três posições e as duas combinações de contraste. Comparar uma captura com a referência, verificar leitura durante o movimento e medir custo com e sem o estádio. Decidir a cor e o enquadramento antes de produzir a arte final.
2. **Fechar um fluxo navegável.** Abertura → prática → Índia → pausa → resultado → replay. Validar também derrota, munição zerada, carga parcial e retomada sem disparo. O primeiro conjunto de telas deve permitir julgar a identidade com e sem o estádio.
3. **Validar a sala.** Criar, entrar, copiar código, falhar, corrigir e reconectar. Testar anfitrião e convidado, nomes longos, seis participantes, tamanhos de 1 a 3 e retorno ao lobby. Atualizar instruções de conexão junto com a mudança de fluxo.
4. **Estender aos demais mapas.** Revisar metrô, travessia e os dois percursos. Depois harmonizar os protótipos separados. Conferir cada estado no cenário correspondente, inclusive sobre fundos claros e escuros.
5. **Consolidar.** Registrar as escolhas validadas em [UI_GUIDELINES.md](UI_GUIDELINES.md), conferir licenças, remover estilos duplicados e manter capturas de testes fora do Git.

### Organização na Godot

- Centralizar fontes, cores, espaçamentos e estados reutilizáveis em `scripts/ui/sports_theme.gd`. Criar um controle de lista compartilhado somente para telas com o mesmo comportamento.
- Isolar a apresentação do estádio em uma cena 3D dedicada ao cliente. Descarregá-la ao trocar de mapa. Evitar carregar ou simular arenas completas atrás da seleção.
- Separar a apresentação dos menus de `scripts/multiplayer/room.gd` por sinais tipados. Manter rede, autoridade, permissões e estado da sala no controlador. HUDs continuam recebendo estado de suas arenas.
- Usar inglês e `tr()` nos textos exibidos. Reaproveitar recursos imutáveis, estilos e ícones Kenney adequados. Atualizar controles quando o estado mudar.

### Verificação prevista

Conferir na Godot em 1280 × 720, 960 × 540, 900 × 600 e 1920 × 1080. Verificar foco, mouse, teclado, retorno por Esc, redimensionamento com menu aberto e ausência de ações duplicadas. Repetir em equipes com aliados vivos após eliminação local.

Usar [o executor do projeto](TESTING.md) e executar `--script tests/fixtures/multiplayer_ui.gd` para verificar abertura, formulários, erro de código, prática, sala cheia nos dois papéis, redimensionamento e transição para a Índia. As verificações visuais exigem renderização.

```powershell
./tools/run_tests.ps1 -Tests ui,subway_visual,street_visual,kangaroo_visual,knife_step
./tools/run_tests.ps1 -Headless -Tests multiplayer,smoke,teams,subway,street_push,kangaroo_movement
./tests/network_rooms.ps1
```

Confirmar efeitos observáveis, como entrada na sala correta, criação de projétil, consumo de munição, resultado de equipe e retorno à sala com o mesmo código. Uma captura isolada comprova apenas a aparência.
