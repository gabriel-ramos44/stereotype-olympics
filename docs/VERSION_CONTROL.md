# Versionamento

O projeto usa Git (branch principal `main`) e Git LFS para modelos `.glb` e `.fbx`. Código, cenas, configurações de importação `.import`, identificadores `.uid`, assets e licenças devem ser versionados. A pasta `.godot` é recriada pela Godot e não deve ser commitada.

## Preparar outra máquina
Instale Git, Git LFS e Godot 4.7.2. Execute `git lfs install` uma vez na máquina, clone o repositório e execute `git lfs pull`. Abra `project.godot` e aguarde a importação dos assets. O atalho local não é versionado porque contém caminhos específicos desta máquina.

## Fluxo de trabalho
- Antes de trabalhar: `git status`.
- Para uma alteração independente: `git switch -c nome-da-alteracao`.
- Revise `git diff` e adicione os arquivos desejados com `git add <arquivos>`.
- Confira `git diff --cached` e faça `git commit -m "Descrição da alteração"`.
- Prefira commits pequenos e completos. Não versione caches, credenciais, logs ou capturas geradas pelos testes.
- Não exclua `.uid` nem configurações `.import`: preservam referências e opções de importação. Apenas os dados importados dentro de `.godot` ficam fora do Git.

## Backup remoto
O primeiro commit é local. Para backup/colaboração, configure um repositório remoto que suporte Git LFS e envie com `git push -u origin main`. Arquivos LFS dependem também do armazenamento LFS do servidor; publicar apenas os ponteiros não inclui os modelos. Nenhum remoto é configurado automaticamente.

## Política atual de publicação
Remoto: https://github.com/gabriel-ramos44/stereotype-olympics.git . Por solicitação do usuário, os envios atuais omitem os objetos LFS (GIT_LFS_SKIP_PUSH=1); modelos permanecem locais. Um clone remoto fica incompleto até o envio futuro desses objetos. Commits usam a identidade do usuário, mensagens em inglês e nenhum trailer de coautoria do assistente.
