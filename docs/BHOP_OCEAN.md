# Ocean: estrutura de teste

Abrir `scenes/kangaroo_ocean.tscn` e usar F6. Mesmos controles e perfil de física do laboratório de canguru. R retorna ao início. A plataforma plana continua em sua própria cena.

O Ocean agora inicia com **movimento arcade**: segurar Espaço + uma direção encadeia saltos e acrescenta 0,7 m/s por salto, até 10,5 m/s. WASD dirige no ar; curvas suaves mantêm o embalo e mudanças bruscas reduzem a velocidade. Sem direção, não há ganho automático. Soltar os comandos permite pousar e frear. Altura/gravididade do salto e colisão permanecem iguais. Nenhum autostrafe é necessário.

Para comparar com Source, marcar `use_source_movement` no nó raiz do Ocean e executar novamente. Na plataforma plana, `scenes/kangaroo_arcade.tscn` testa o perfil fácil e `scenes/kangaroo_bhop.tscn` preserva Source. Configuração compartilhada imutável, sem contador de combo oculto por participante. `arcade_hop` verifica ganho por saltos reais, limite, curvas, frenagem e saltos parados.

**V** alterna primeira/terceira pessoa apenas no Ocean (`ocean_sandbox.gd`). Em primeira pessoa, o modelo local fica oculto e a câmera acompanha o corpo físico a 1,65 m, sem o balanço da animação; demais participantes permanecem visíveis. Começa em terceira pessoa e mantém o modo escolhido ao reiniciar a posição.

Fonte local: `assets/cs_source_maps/bhop_ocean/bhop_ocean.bsp` (VBSP 20). Importação própria em `tools/import_bhop_ocean.gd`, executável com Godot `--headless --path . --script tools/import_bhop_ocean.gd`. Gera `scenes/environment/bhop_ocean/structure.tscn`: 4577 triângulos visuais e 397 brushes sólidos/playerclip convertidos em colisores convexos. Unidades Source em 0,0254 m, eixo vertical Z convertido para Y. Aparência neutra sem texturas externas; cores direcionais simples para legibilidade independente da iluminação original. Superfícies sky/nodraw e volumes de trigger ficam invisíveis.

O nascimento original fica preservado em SourceSpawn. O teste começa no destino original `tele_` (TestStart), pois os spawns originais ficam em uma sala de entrada que depende dos teletransportes Source. Câmera faz raycast para evitar atravessar paredes.

Somente estrutura estática: sem teletransportes, checkpoints, trigger_push, lógica de plataformas móveis, água, sons, props MDL ou lógica de conclusão. Brush entities são importadas em sua geometria compilada, sem executar movimentos ou transformações de entidades. Não há garantia de completar o percurso original sem esses mecanismos. Displacements e colisões de props não são reconstruídos por este importador. A recuperação por queda abaixo de -500 m e R são recursos do sandbox. Arquivos originais e autoria do mapa permanecem intactos; conversão local para testes não atribui uma licença nova ao mapa.

`./tools/run_tests.ps1 -Tests ocean_visual` verifica nascimento sobre colisão real, salto, pouso e retorno ao ponto inicial, além de capturas de gameplay e visão geral ignoradas pelo Git. `bhop` cobre a física de movimento do laboratório.
