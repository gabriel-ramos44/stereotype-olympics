# Regras do projeto

## Interfaces
Todas as interfaces novas ou alteradas devem seguir [docs/UI_GUIDELINES.md](docs/UI_GUIDELINES.md).

Direção aprovada: HUD mínimo com identidade própria inspirado no Wii Sports / Frutiger Aero. Usar superfícies de vidro translúcidas, brilho suave, cantos arredondados e bordas azul-celeste. Durante o jogo, mostrar somente a vida do jogador local (três corações) e o medidor curvo de força, contextual ao carregamento, com progressão verde → amarelo → laranja → vermelho. Não exibir vida do adversário, placares, títulos, listas de controles ou painel de esquiva permanentemente. Não mostrar trajetória do projétil.

Reutilize `scripts/ui/sports_theme.gd` e os packs Kenney locais quando adequados. Mantenha HUD e regras da partida separados. Consulte as diretrizes antes de criar menus, HUDs, diálogos e resultados. Verifique visualmente as telas na Godot, incluindo legibilidade, estados e redimensionamento. Não introduza mecânicas novas como parte de uma alteração visual sem solicitação do usuário.

## Git
- Commits devem usar a identidade do usuário: gabriel-ramos44 <gabriel.santosramos@live.com>.
- Mensagens de commit sempre em inglês.
- Não adicionar Co-authored-by do Codex ou de outro assistente.
- Por enquanto, publicar somente o Git comum; não enviar objetos Git LFS sem nova solicitação. Usar GIT_LFS_SKIP_PUSH=1 no push e manter os objetos LFS locais.
