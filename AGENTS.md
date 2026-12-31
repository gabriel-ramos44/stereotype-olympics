# Regras do projeto

## Interfaces
Todas as interfaces novas ou alteradas devem seguir [docs/UI_GUIDELINES.md](docs/UI_GUIDELINES.md).

Direção aprovada: festival esportivo, validado na Índia e estendido ao restante do jogo. Usar superfícies foscas creme, texto azul profundo, ação coral, detalhes teal/amarelo, tipografia forte, cantos arredondados e sombras curtas, conforme as diretrizes. Manter HUD mínimo e específico de cada modalidade. Os indicadores da partida não usam painel creme: são ícones e números com contorno azul-escuro (`scripts/ui/hud_ink.gd`). Na Índia, mostrar somente a vida do jogador local (três corações), um contador compacto de munição local e o medidor curvo de força, contextual ao carregamento, com progressão verde → amarelo → laranja → vermelho. Não exibir vida do adversário, placares, títulos, listas de controles ou painel de esquiva permanentemente. Não mostrar trajetória do projétil.

Reutilize `scripts/ui/sports_theme.gd` e os packs Kenney locais quando adequados. Mantenha HUD e regras da partida separados. Consulte as diretrizes antes de criar menus, HUDs, diálogos e resultados. Verifique visualmente as telas na Godot, incluindo legibilidade, estados e redimensionamento. Não introduza mecânicas novas como parte de uma alteração visual sem solicitação do usuário.

## Git
- Commits devem usar a identidade do usuário: gabriel-ramos44 <gabriel.santosramos@live.com>.
- Mensagens de commit sempre em inglês.
- Não adicionar Co-authored-by do Codex ou de outro assistente.
- Por enquanto, publicar somente o Git comum; não enviar objetos Git LFS sem nova solicitação. Usar GIT_LFS_SKIP_PUSH=1 no push e manter os objetos LFS locais.

## Idioma do jogo
Todo texto exibido ao jogador deve ser escrito em inglês, incluindo HUD, botões, menus, ajuda e resultados. Usar `tr("English source text")` nas strings de interface para permitir localização futura. Ainda não implementar seletor de idioma nem traduções sem solicitação. Esta regra não exige traduzir a documentação interna ou as conversas com o usuário.



## Manutenabilidade e desempenho
- Implementar novas funcionalidades com responsabilidades claras desde o início. A arena coordena a partida; personagem executa ações; controlador de IA decide; HUD apresenta; cenário e efeitos ficam em seus módulos.
- Preferir sinais tipados para eventos entre gameplay e apresentação. Referências diretas de contexto/câmera são permitidas quando simplificam o código. Não introduzir um barramento global, ECS ou hierarquias genéricas sem uma necessidade concreta.
- Reutilizar malhas, materiais e animações imutáveis; manter recursos mutáveis por instância (por exemplo transparência da coleta e cápsula do personagem).
- Não recriar nem atualizar recursos de física/UI a cada frame quando o estado não mudou. Não introduzir pooling sem evidência de gargalo.
- Testar resultados observáveis: criação/colisão de projétil, consumo de munição, fim da rodada. Um temporizador encerrado sozinho não comprova o comportamento.
- Calcular trajetórias a partir da origem real de liberação e usar a gravidade do projétil como fonte única. Preservar os comportamentos existentes ao refatorar e verificar a interface na Godot.
- Não versionar capturas de testes nem seus arquivos `.png.import`; versionar os `.uid` dos scripts.

## Cada um por si
Todos os minigames são cada um por si, com até seis participantes. Usar o registro `actors` e as consultas de vivos, não os aliases de duelo, para regras, alvos e segurança das coletas. `is_player` indica controle local. A partida termina pela própria regra, não pela derrota isolada do jogador. Cada arena informa o resultado em `match_report()`, usado pelos pontos do campeonato (ver `docs/MULTIPLAYER.md`); atualizar os testes ao alterar essas regras.

## Aparências e expressões
Manter o modelo/esqueleto/UVs base compartilhados. Novas skins devem ser configuradas por recursos `character_appearance.gd`, com skin original, base facial limpa compatível e atlas de expressões coordenadas. Não inserir caminhos de skins ou índices específicos de um personagem no controlador visual. Compartilhar texturas/shader e manter apenas os parâmetros de estado por instância. A apresentação facial reage aos sinais do personagem, sem alterar combate ou recriar texturas durante a partida. Validar alinhamento de olhos, sobrancelhas, boca e identidade visual no modelo, além da independência entre personagens.
