# Execução confiável dos testes

Usar PowerShell 7 e o executável console da Godot. Na raiz do projeto:

```powershell
./tools/run_tests.ps1
./tools/run_tests.ps1 -Tests smoke,teams,ai_posture
./tools/run_tests.ps1 -Headless
```

O modo padrão executa todos os testes `.gd` diretamente em `tests/`, com renderização quando a suíte precisa de imagens/UI e modo headless nas demais. `-Headless` sem seleção executa apenas as suítes compatíveis. Uma seleção de testes visuais com `-Headless` é rejeitada em vez de esperar por frames que não serão renderizados. Ao adicionar uma suíte que precisa de renderização, incluir seu nome na lista `$rendered` do executor.

A engine pode ser fornecida por `-GodotPath` ou pela variável `GODOT_BIN`; o caminho local conhecido é o fallback e, fora desta máquina, o comando `godot` no PATH também é aceito. Cada teste tem um processo separado e limite padrão de 60 segundos (`-TimeoutSeconds`). Em falha/timeout o executor encerra somente a árvore de processos que criou e continua as demais suítes.

Uma suíte só passa se:

- Encerrar com código 0 antes do limite.
- Não registrar erro de script, asserção ou outro erro da engine.
- Imprimir `TEST_RESULT: PASS` ao final, depois de todas as verificações.

Asserções da Godot, sozinhas, não garantem código de saída diferente de zero; mensagens intermediárias `PASS:` também não são confirmação final. O executor retorna 1 se qualquer teste falhar. Logs completos ficam em `tests/run-<suite>.stdout.log` e `.stderr.log`, ignorados pelo Git. As únicas exceções aos erros são restrições conhecidas deste host: gravação de `user://logs`, leitura do certificado raiz e erro de gravação do cache de shaders confirmado pela linha `_save_to_cache`. Os logs completos são verificados depois da saída para não interpretar como erro uma linha de contexto ainda incompleta.

## Verificar o próprio executor

```powershell
./tests/test_runner.ps1
```

As fixtures em `tests/fixtures/` não entram na execução padrão. A autoverificação confirma sucesso normal e rejeição de asserção, `push_error`, timeout (mesmo após imprimir marcador), ausência de marcador e saída não zero. As mensagens FAIL dessas fixtures são esperadas; o script externo só conclui com sucesso se todos os resultados forem os previstos.

## Reconstrução visual determinística

```powershell
./tests/art_build.ps1
```

Compara o SHA-256 da arte atual com uma reconstrução normal e outra com o arquivo de saída temporariamente ausente. A comparação pressupõe a mesma versão da Godot e os mesmos assets importados. Um backup local é restaurado em `finally`. Executar sem a Godot/editor gravando a cena ao mesmo tempo. Para aceitar uma alteração intencional do cenário, reconstruir primeiro com `tools/build_courtyard_art.gd`; depois executar esta verificação.

## Minigame do metrô

Executar `./tools/run_tests.ps1 -Tests subway,subway_visual`. `subway` verifica fotos reais sem meta de três, eliminação permanente, relógio e limites de captura, participantes de 1–6, classificação/empate, bots, equipes com aliados vivos e replay; `subway_visual` exige janela e verifica relógio, captura, bloqueio do eliminado, resultados, entrada e redimensionamento, além das poses. Consulte [JAPAN_SUBWAY.md](JAPAN_SUBWAY.md). Capturas locais não são versionadas.

## Regressão de postura da IA (Índia)

`ai_posture.gd` cria uma partida 3x3. Confirma que o Ctrl local não agacha nenhum dos cinco bots ao recuperar uma esquiva, que uma cápsula baixa recupera a altura e que um teto realmente impede essa recuperação até o bot sair de baixo dele.
