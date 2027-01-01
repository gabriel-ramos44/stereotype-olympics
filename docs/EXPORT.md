# Gerar o jogo

`export_presets.cfg` tem as configurações `Windows` e `Linux`, ambas de 64 bits. Os modelos de exportação do Godot 4.7.2 precisam estar instalados. Os `assets` que não estão no Git também são necessários.

```powershell
$godot = 'D:/PROJETOS/car-garage/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --export-release Windows "D:/PROJETOS/stereotype-olympics-jogo/Stereotype Olympics/Stereotype Olympics.exe"
& $godot --headless --path . --export-release Linux "D:/PROJETOS/stereotype-olympics-jogo/Linux/Stereotype Olympics/Stereotype Olympics.x86_64"
```

- As pastas de destino precisam existir. Os quatro arquivos gerados em cada uma devem ficar juntos.
- Para o Windows, envie um `.zip`. Para o Linux, envie um `.tar.gz` criado no Linux ou no WSL, porque um `.zip` feito no Windows perde a permissão de executar:

```sh
cd /mnt/d/PROJETOS/stereotype-olympics-jogo/Linux
tar --owner=0 --group=0 --mode='u+rwX,go+rX,a+x' -czf "../Stereotype Olympics Linux.tar.gz" "Stereotype Olympics"
```

- Todos na sala precisam de versões geradas a partir do mesmo commit.
- O Godot ignora pastas que têm o próprio `project.godot`. Um arquivo usado de dentro delas funciona no editor e falta no jogo gerado.
- `exclude_filter` deixa de fora testes, ferramentas e packs sem uso. Antes de usar um desses packs no jogo, retire-o do filtro nas duas configurações.
- Depois de gerar, abra o menu e os seis mapas na versão exportada. Arquivos que faltam só aparecem fora do editor.
