# Ambientação do pátio

A cena `scenes/courtyard_blockout.tscn` mantém o piso, limites, coberturas, colisões e marcadores usados pela partida. Sua instância `scenes/environment/courtyard_art.tscn` contém apresentação e colisões estáticas associadas aos modelos: fachadas, detalhes dos muros, caixas, toldos, caixas d’água, postes e cabos.

Direção: bairro estilizado em areia, terracota e madeira, com pequenos acentos em verde azulado. Volumes altos ficam fora da área jogável. Não cobrir o centro nem estreitar as quatro entradas, as rotas laterais ou os acessos às coletas. Os adereços pequenos permanecem junto ao perímetro, fora da circulação principal. Postes ficam destacados das fachadas nas laterais, ligados por cabos tubulares estáticos com flecha; fios não podem ficar embutidos nos prédios. Variar número de andares, tipos de abertura, recuos e coberturas, em vez de repetir uma fachada única. A primeira passagem prioriza silhuetas e leitura; ainda não reproduz o acabamento pintado da referência.

## Fontes
- Kenney Modular Buildings local: módulos completos de portas/janelas com preenchimento azul, varandas, arcos, peitoris, toldos, telhados, volumes de cobertura, edifícios de fundo e aparelhos de ar-condicionado. Acabamento adicional com `window-brown`, `window-brown-wide`, `window-brown-round-top` e `door-brown`, seguindo os exemplos de casas do pack. O construtor identifica as faces azuis conectadas pela paleta/UV dos módulos para alinhar o acabamento; esse processamento ocorre apenas ao reconstruir a cena, nunca durante o jogo. As molduras mantêm o preenchimento azul e as portas substituem visualmente as aberturas térreas. Os módulos originais preservam seus materiais; não são substituídos por caixas com molduras isoladas.
- Street Props pack(PH) local: postes de fiação, barris, vasos e caixas de papelão. Os OBJ possuem escala e pivôs de exportação diferentes; o construtor normaliza as dimensões sem alterar os arquivos originais. Os arquivos e metadados fornecidos no pack são preservados.
- Volumes, molduras, toldos, fiação e caixas d’água simples construídos no projeto, usando materiais compartilhados.

## Edição e reconstrução

As fachadas podem ser movidas como unidades na cena de arte. Suas superfícies são agrupadas por material para reduzir chamadas de desenho, mantendo culling por fachada. Para mudar dimensões, distribuição, paleta ou componentes individuais, editar `tools/build_courtyard_art.gd` e executar o binário da Godot com:

```
--headless --path . --script tools/build_courtyard_art.gd
```

Isso sobrescreve a cena de arte. Reconstrói também as colisões dos prédios e dos adereços. A arquitetura modular usa malhas côncavas estáticas de baixa complexidade para respeitar silhuetas e aberturas; postes usam cilindros ajustados ao tronco e barris/vasos/caixas usam cilindros ou caixas. Cabos e detalhes decorativos altos ficam sem colisão. Não recolocar os limites invisíveis do blockout nem limitar a posição do personagem por coordenadas; o retângulo PLAY_AREA serve apenas ao planejamento da IA e das coletas. Cabos e detalhes são estáticos; nada é gerado ou atualizado por frame durante a partida.

Validar com `tests/blockout.gd` (inícios, conexões, entradas e coletas), `tests/courtyard_art.gd` (colisões da arquitetura, encaixes e vista de apresentação) `tests/scenery_collision.gd` (movimento contra poste/prédio e impacto real de projétil), e testes de combate/equipes. As capturas ficam em `tests/` e não devem ser versionadas.

O desgaste estático e a origem das texturas estão descritos em [WEATHERING_ASSETS.md](WEATHERING_ASSETS.md).
