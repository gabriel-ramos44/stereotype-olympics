# Ambientação do pátio

A cena `scenes/environment/courtyard_structure.tscn` é a fonte editável do piso, coberturas, colisões e marcadores usados pela partida. `scenes/courtyard_blockout.tscn` herda essa estrutura e adiciona iluminação, céu, névoa, piso externo e arte. Sua instância `scenes/environment/courtyard_art.tscn` contém apresentação e colisões estáticas associadas aos modelos: fachadas, detalhes dos muros, caixas, toldos, caixas d’água, postes e cabos.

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

Isso sobrescreve a cena de arte. O construtor lê somente `courtyard_structure.tscn`, sem carregar a composição visual que irá gerar. Pode reconstruir o arquivo de arte ausente. IDs de recursos e nós gerados são normalizados para manter diffs estáveis; uma reconstrução sem mudanças deve produzir o mesmo SHA-256. `tests/art_build.ps1` verifica a repetibilidade e a reconstrução com o destino ausente. Reconstrói também as colisões dos prédios e dos adereços. A arquitetura modular usa malhas côncavas estáticas de baixa complexidade para respeitar silhuetas e aberturas; postes usam cilindros ajustados ao tronco e barris/vasos/caixas usam cilindros ou caixas. Cabos e detalhes decorativos altos ficam sem colisão. Não recolocar os limites invisíveis do blockout nem limitar a posição do personagem por coordenadas; o retângulo PLAY_AREA serve apenas ao planejamento da IA e das coletas. Cabos e detalhes são estáticos; nada é gerado ou atualizado por frame durante a partida.

Validar com `tests/blockout.gd` (inícios, conexões, entradas e coletas), `tests/courtyard_art.gd` (colisões da arquitetura, encaixes e vista de apresentação) `tests/scenery_collision.gd` (movimento contra poste/prédio e impacto real de projétil), e testes de combate/equipes. As capturas ficam em `tests/` e não devem ser versionadas.

O desgaste estático e a origem das texturas estão descritos em [WEATHERING_ASSETS.md](WEATHERING_ASSETS.md).

## Cidade de fundo e iluminação

Manter a intenção aprovada de luz quente/amarelada para a ambientação. Evitar clarear tanto que o reboco perca detalhe; a luz ambiente ligeiramente fria deve permitir ler personagens nas sombras, sem neutralizar a direção quente.

O céu usa o panorama local `sky_105_2k/sky_105_2k.png` com `PanoramaSkyMaterial`. É estático; não há nuvens volumétricas ou ciclo de horário. A rotação aproxima o azimute do horizonte iluminado ao sol existente. Energia do sol 0.76, ambiente 0.42; cor quente do sol preservada. Sombras direcionais concentradas em 45 m ao redor da câmera; parâmetros de bias padrão preservados para evitar acne nos materiais.

`tools/build_city_backdrop.gd` cria duas camadas de prédios remotos com distribuição/altura determinísticas, terraços e volumes recuados. Camada próxima com janelas e cornijas simples; distante com tons atmosféricos de menor contraste. A geometria é consolidada em duas malhas/material opacos, sem física, sem sombra projetada e sem atualização durante o jogo. Não usar essas construções como limites da arena: os prédios próximos com colisão continuam delimitando a partida.

O construtor principal salva essas malhas na cena. A vista de teste passou de 671 para 665 chamadas de desenho ao substituir os antigos quatro edifícios de fundo detalhados pelas duas camadas. Isso não representa benchmark de FPS: a cidade ampliada ainda adiciona triângulos e o panorama ocupa memória.

## Fechamento das frestas e profundidade dos edifícios

Cada fachada recebe um retorno estreito de alvenaria de 10 cm no encontro com o próximo módulo, com acabamento visível e colisão. As peças acompanham o espaçamento das fileiras e não bloqueiam rotas internas. O fechamento fica nas extremidades dos módulos, sem cobrir os recessos de portas e janelas.

Um volume simples de alvenaria (`RearMasonry`) prolonga cada edifício por mais 11,1 m atrás da malha modular original, começando depois de sua face traseira. Assim, vistas elevadas a partir das caixas encontram telhados/volumes sólidos em vez de enxergar o vazio imediatamente atrás de casas baixas. A cota do fechamento fica discretamente abaixo do telhado original e varia poucos centímetros para evitar superfícies coplanares nos encontros externos.

O construtor consolida esses volumes nas fachadas e gera colisão junto com o restante da arquitetura. O fechamento das frestas não usa planos transparentes nem mudanças na câmera. A solução é exclusiva da construção desta arena. `tests/scenery_collision.gd` verifica frestas nas quatro fileiras e cobertura atrás das fachadas; a verificação visual inclui `seam-filled.png` e `roof-backing.png`, não versionados.

## Piso externo liso e névoa mais densa

Exclusivos deste level: `IndiaExteriorGround` é um plano opaco de cor terra, sem textura, de dois triângulos, 3,5 cm abaixo do piso original para evitar z-fighting. Não tem física e não amplia a arena jogável.

A névoa simples de profundidade no Environment local começa a 32 m da câmera e chega à intensidade máxima aos 68 m, curva 1.35. O tom marrom quente ajuda a ocultar detalhes externos; o efeito no céu é limitado a 0.08. Não há partículas ou volumetria. A progressão é relativa à câmera: trechos da arena vistos a grande distância também podem receber um pouco de névoa.

Névoa visual não elimina objetos da renderização e não garante melhoria de desempenho. O plano adiciona uma chamada de desenho na vista de comparação (697 → 698); não foi medido FPS. Culling/LOD devem ser tratados separadamente caso haja gargalo medido. `tests/india_haze.gd` verifica a alteração real de cor em um painel distante e a preservação do painel próximo no renderizador atual.

## Colinas distantes da Índia

`tools/build_india_hills.gd` cria duas malhas opacas de relevo, salvas em `IndiaDistantHills` na cena de arte desta arena. Não há script ativo em runtime, textura, colisão ou sombra projetada. São 1.920 triângulos no total e duas chamadas de desenho adicionais na vista de comparação (698 → 700), sem benchmark de FPS.

Os perfis determinísticos criam grupos de colinas com vales baixos/abertos, evitando uma muralha uniforme. A camada próxima ocupa aproximadamente 105–190 m; a distante, 205–335 m. As cores areia/marrom acinzentado e a variação suave por face são gravadas na malha. Como a névoa da arena fica totalmente opaca aos 68 m, somente os materiais das colinas ignoram essa névoa, usando tons atmosféricos já preparados para manter as duas silhuetas legíveis. A névoa nos demais elementos e na área jogável permanece igual.

A reconstrução continua pelo construtor principal descrito acima. As colinas não são um recurso global: outros levels escolhem seu próprio horizonte e seus efeitos.
