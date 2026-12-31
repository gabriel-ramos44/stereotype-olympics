# Produção de personagens Base15

O artista fornece **um GLB completo e vestido** por identidade. A equipe do jogo prepara o conceito, adapta as peças, mantém o corpo compartilhado e valida a aparência. Para corrigir um modelo existente, vá à [revisão rápida](#revisão-rápida). Para reutilizar uma solução, consulte as [referências por peça](#referências-por-peça). As modalidades com o [sistema anterior](CHARACTER_SKINS.md) continuam nele até uma integração específica.

## Fluxo rápido com HY3D.dev

A [skill base15](../.agents/skills/base15/SKILL.md) é local ao projeto. Use PowerShell na raiz com Godot 4.7.2 e recursos importados. Se necessário defina GODOT_BIN com o caminho do executável de console. A conversão da imagem para GLB ocorre no site pelo usuário. O restante usa Godot no projeto, sem inferência 3D local.

```powershell
./tools/character.ps1 -Id base15 -Mode reference
./tools/character.ps1 -Id novo15 -Mode new -Profile long -Source 'C:/caminho/modelo.glb'
# Substitua novo15 por um ID livre e ajuste tools/characters/<id>.json antes de gerar
./tools/character.ps1 -Id novo15 -Mode build
```

- **reference** gera tests/base15-reference.png, vista frontal ortográfica da Base15.
- **new** protege arquivos existentes, copia e inspeciona a fonte e cria a receita. **inspect** repete a inspeção. Aceita uma superfície triangular indexada, aplica a transformação do nó, centraliza, normaliza e informa dimensões, UVs e triângulos. A frente esperada é +Z. Use yaw em graus para corrigir a orientação. height é a altura alvo em unidades do jogo, width e depth são multiplicadores. Parta de 3.8, 1 e 1.
- **build** gera a aparência comprimida, cria a cena se faltar e executa **check**. Esse modo verifica os canais da base e amostra 43 clipes, testa a gola em oito ângulos, as expressões e gera a prancha. **review** apenas renderiza. Os testes usam janelas da Godot. Verifique tests/<id>-review.png. A primeira linha compara a base com frente, perfil e costas. A segunda mostra conceito opcional ou repouso, arremesso, corrida e agachamento. A terceira mostra três paletas e rosto. Sem catalog, repete a aparência original.
- O modo `new` oferece [long](../tools/characters/long.gd) e [short](../tools/characters/short.gd) como pontos de partida. A receita aceita perfis especializados e escolhe profile, hair, hair_tint, paint e colors. Use concept com caminho de imagem do projeto e catalog com a chave de variant_sets. O material plain gera cores básicas para inspecionar o encaixe. Use um pintor próprio para estampas. O fluxo não reconhece automaticamente costuras, peças ou orientação.
- Os antigos build_surfer15.gd e build_explorer15.gd continuam disponíveis como atalhos. Confira as receitas [surfer15](../tools/characters/surfer15.json) e [explorer15](../tools/characters/explorer15.json).

## Revisão rápida

Use este fluxo para uma correção pontual. Os comandos usam os modos existentes de [character.ps1](../tools/character.ps1). Substitua `surfer15` pelo nome da receita, que pode diferir do ID no catálogo.

1. **Localize o defeito.** Abra `tools/characters/<id>.json` e a captura disponível. Se faltar uma referência atual, rode `./tools/character.ps1 -Id surfer15 -Mode review`. Guarde uma cópia local de `tests/<id>-review.png` antes de sobrescrevê-la. Compare com o conceito somente se houver dúvida sobre a intenção.
2. **Isole a causa.** Amplie a região de frente, em três quartos e de perfil. Se a cor parece errada, oculte temporariamente uma peça na prévia para identificar a superfície visível. Compare a pose de vínculo com a pose que revela o defeito. Consulte apenas a linha pertinente abaixo.
3. **Corrija na origem.** Edite o perfil, o pintor ou a receita. Se o perfil servir a outras roupas, isole o ajuste em uma especialização ou valide todos os consumidores afetados. Preserve o GLB e a base compartilhada.
4. **Regenere uma vez por ajuste.** Use `./tools/character.ps1 -Id surfer15 -Mode build` para receita, geometria, pesos ou texturas geradas. Para shader ou catálogo isolado use `-Mode check`. Ambos já geram a prancha. `review` renderiza a aparência salva e não recompila o traje.
5. **Confira os dois lados da junção.** Repita câmera, luz, escala e fase da animação. Verifique a região em repouso e sob flexão, incluindo o ângulo oposto. Se a camisa invadia o short, confirme também que o short não avançou sobre a camisa. Entregue uma comparação local ou captura final, o teste executado e qualquer defeito restante.

| Sintoma | Onde agir |
|---|---|
| Estampa atravessa a cintura ou a roupa de baixo aparece na barra | No perfil, siga a dobra real ao redor do corpo. Para tecido solto, recue o cós e dobre a borda externa até a junção interna. Mantenha os pesos contínuos na emenda. Confira de baixo e com uma perna elevada. |
| Pele com a cor da roupa, pescoço vazado ou mão cortada | Identifique pele residual do GLB vestido. Recorte ou recue só essa região e deixe a pele da Base15 preencher o decote ou punho. Preserve um anel de pele dentro da roupa e confira nuca, laterais e rotação do pulso. |
| Botões duplicados, bordado fora da barra ou calçado tingido | No pintor, meça os relevos **depois** do ajuste. Delimite por peça e siga o contorno local. Compartilhe o cálculo da barra entre perfil e pintura. Ao retirar um detalhe, remova também sua máscara de acabamento e o relevo específico. |
| Barra ou cintura acompanha uma perna | Confira os pesos na transição entre pelve e coxas durante corrida e agachamento. Ajuste a faixa de influência no perfil do traje. |
| Mechas cruzadas, têmporas vazias ou brilho excessivo | Confira primeiro o volume de frente, perfil e nuca. Alinhe fios e tangentes à curva de cada mecha. Ajuste o brilho na receita e confira em estúdio e na arena. Veja [Materiais Base15](#materiais-base15). |

### Referências por peça

Abra a receita mais próxima do problema. Siga `profile` até `tools/characters/<profile>.gd` e `paint` até `tools/<paint>_textures.gd`. Os nomes de cabelo `quiff` e `side_part` são resolvidos em [build_character.gd](../tools/build_character.gd). Reutilize a técnica e meça os limites no novo GLB.

| Receita | Perfil | Consultar para |
|---|---|---|
| [Surfista](../tools/characters/surfer15.json) | `whole_surf` | Superfície contínua com mangas curtas, estampa, dobra sobre a bermuda e pés descalços |
| [Explorador](../tools/characters/explorer15.json) | `whole_explorer` | Superfície contínua com gola aberta, dobra da nuca, cinto, bolsos e botas |
| [Executivo de terno](../tools/characters/salaryman15.json) | `whole_suit` | Superfície contínua com lapelas, punho da camisa sob o paletó e gravata separada |
| [Executivo de camisa](../tools/characters/shirt15.json) | `whole_shirt` | Superfície contínua com mangas compridas, gola social e penteados intercambiáveis com o terno |
| [Passageira](../tools/characters/passenger15.json) | `whole_passenger` | Superfície contínua com proporções femininas e gola arredondada |
| [Kurta laranja](../tools/characters/india15.json) | `whole_kurta` | Superfície contínua com bordado preso ao tecido, acabamento dourado e calça volumosa |
| [Kurta branca](../tools/characters/indiawhite15.json) | `whole_white_jacket` | Superfície contínua com materiais separados nas dobras, decote em V e abertura na barra |
| [Homem de turbante](../tools/characters/turban15.json) | `whole_vest` | Superfície contínua com cava do colete, túnica longa e sandálias pintadas pelo relevo. O turbante ainda vem de `long_vest` |

## 1. Conceito e modelo de entrada

1. Definir a identidade, a paleta, a silhueta, o penteado, as roupas e os acessórios. Registrar as exceções, como o australiano descalço apesar do chinelo na referência.
2. Produzir o mockup na direção de [menu-concept.png](visual/menu-concept.png). Para gerar o GLB, preparar uma vista frontal inteira em pose A, câmera sem perspectiva acentuada, luz neutra, braços separados do tronco, mãos livres, pés visíveis e fundo liso. Usar as proporções da Base15. Mostrar perfil e costas em referências separadas quando o corte exigir.
3. Para HY3D.dev prefira rosto liso, sem olhos, sobrancelhas, nariz ou boca desenhados. Preserve orelhas, cabelo e volumes pedidos, como barba e turbante. Separe visualmente pele, punhos, barras e calçados. Evite detalhes quase ocultos, como uma faixa de cinto sob a camisa, salvo quando essenciais ao conceito. Para apresentação, use o rosto gráfico. O importador espera uma malha única. Texturas, rig e animações de origem são dispensáveis.
4. Conferir todas as malhas, superfícies, transformações e texturas antes de recortar. Arquivar a fonte como `assets/characters/<id>_source.glb`. Usar um identificador como `surfer15` nos arquivos e comandos.

## 2. Corpo compartilhado

O [gerador da base](../tools/build_base15.gd) transforma `base15_source.glb` em `assets/characters/base15.scn`. O corpo completo tem 15.000 triângulos. Trabalhar em pose A com Y para cima, frente +Z, sola em Y ≈ 0 e altura de referência de 3,8 unidades sem cabelo. O corpo fica em `Scene/Root/Skeleton3D/Body`.

Preservar os índices de vínculo da Skin, os pesos, UV de pintura, UV2 facial e a máscara de vértices. A base já incorpora pés, mãos, cabeça e cintura corrigidos. [base15_geometry.gd](../tools/base15_geometry.gd) aplica as proporções uma vez. Usar `silhouette` nas peças apenas se foram modeladas no espaço anterior à correção, como a camisa do australiano. Para peças ajustadas sobre a base final, pular essa transformação.

Só reconstruir a base quando mudar anatomia, rig ou UV compartilhado. Nesse caso, regenerar e validar todas as aparências dependentes. Copiar os arrays antes de qualquer recorte e preservar o recurso original.

## 3. Montagem de uma aparência

Use tools/build_character.gd e uma receita por personagem. Fontes com várias peças exigem tratamento específico. Preserve as transformações e adapte os limites de corte ao traje.

| Componente | Como usar |
|---|---|
| Corpo | Deixar `exposed_body` vazio para o corpo inteiro. Para um traje fechado, remover só os triângulos ocultos da cópia, preservando vértices e canais. Ajustar localmente sob gola, mangas e barras com `Geometry.deform`. |
| Roupa | Usar `shirt` e `shorts` para parte superior e inferior. [base15_weights.gd](../tools/base15_weights.gd) transfere e normaliza até quatro influências. Escolher o perfil pela cobertura e pelo movimento esperado da peça. |
| Calçados e acessórios | Usar `footwear` e `accessories` para malhas opcionais no mesmo espaço de vínculo. Vincular objetos rígidos ao osso adequado pelo nome na Skin. Conferir flexão dos dedos e contato das solas para calçados. |
| Cabelo | Se a malha de origem funcionar, preservar a silhueta e conferir UVs e tangentes. Para mechas próprias, estender [base15_hair.gd](../tools/base15_hair.gd) e definir `sides` e `crown`, como em [surfer15_hair.gd](../tools/surfer15_hair.gd). Ajustar o contorno em `cap` se necessário. O gerador usa a cabeça final, o vínculo Head, uma textura de fios comum e matiz opcional. |
| Materiais | [base15_textures.gd](../tools/base15_textures.gd) fornece `material` com acabamentos CLOTH, LEATHER e METAL, textura e cor. Se preservar o UV do GLB, aplicar o material diretamente. Para refazer o UV, implementar `pigment` e chamar `garment` depois de `bake_skin`. Fazer reprojeção antes de reutilizar imagens com UV diferente. |
| Pele e rosto | Definir `skin_color`, `flush_color` e `shadow_color` antes de `bake_skin`. Montar todas as peças antes de calcular a oclusão. Passar os arrays do corpo visível e o [perfil facial](CHARACTER_FACES.md). A geração prepara os olhos, sobrancelhas e oito bocas a partir de máscaras vetoriais. O atlas limpo preserva a pele sem traços fixos. Ver [exemplo](../tools/surfer15_textures.gd). |

Salvar `assets/characters/appearances/<id>.res` com [base15_appearance.gd](../scripts/characters/base15_appearance.gd), derivado de `character_appearance.gd`. Criar `assets/characters/<id>.tscn` herdando de `base15.scn` e atribuir o recurso a `appearance`. O método `dress` monta as peças no carregamento. Reutilizar malhas, texturas e animações. Manter pose facial, piscar e parâmetros mutáveis por instância.

Cada combinação de roupa, corpo recortado e oclusão é preparada em conjunto. Trocar uma peça que mude a cobertura exige rever a máscara e gerar a textura de pele novamente.

### Superfície contínua do GLB

É o método aprovado para roupas, mãos e antebraços. O GLB permanece como uma única superfície, com gola, mangas, punhos e mãos esculpidos. A Base15 fornece cabeça, pescoço, rosto, cabelo, esqueleto e animações. Isso evita punhos rasgados, golas inventadas e frestas entre peças em movimento. As mãos maiores do GLB fazem parte do visual aprovado.

- [base15_shell.gd](../tools/base15_shell.gd) reúne as ferramentas compartilhadas. [whole_long.gd](../tools/characters/whole_long.gd) é o ponto de partida para mangas compridas e [whole_shirt.gd](../tools/characters/whole_shirt.gd) é o exemplo mais simples. [whole_surf.gd](../tools/characters/whole_surf.gd) mostra mangas curtas, antebraços do GLB e pés da Base15.
- Informe no `_init` do perfil os limites da peça em coordenadas da **fonte**: `arm_top`, `waist_cut`, `shoe_cut`, `crease`, `rim`, `collar_front` e `collar_back`. Implemente `cuff_line` e ajuste `settle`. O pintor recebe coordenadas **depois** de `settle`.
- Corte pela dobra esculpida com `seam`, nunca por um plano horizontal. Suavize posições e pesos ao longo da emenda.
- Use em `arm_top` o maior valor que não selecione o tronco. `settle` deve dar o mesmo resultado para tronco e braço nessa altura, ou a axila abre.
- Mantenha a influência dos braços fora da gola com `Shell.steady`. Barras longas acompanham a pelve com `weights.hip_blend`.
- A pele do GLB fica em `limbs`. O pintor chama `bake_limbs` depois de `bake_skin` para gerar `limb_texture`. As mãos usam o mesmo material do rosto e recebem a mesma luz.
- Remova a pele da Base15 escondida sob a roupa, sem cortar acima de Y 2,50 nas laterais, para não abrir a mandíbula. Os vértices, UVs e pesos restantes do corpo não mudam.
- As 360 animações Cinevva e o esqueleto original ficam em `assets/characters/animation_rig.scn`, gerado por [build_animation_rig.gd](../tools/build_animation_rig.gd). Personagens Base15 devem ler as animações desse arquivo. O modelo antigo `character-medium.glb` continua necessário para as aparências que ainda não migraram e para algumas ferramentas.
- Para mudar só a sobrancelha do rosto neutro de um personagem, definir `neutral_brow` na identidade facial (ponta externa, meio e ponta interna; valores maiores ficam mais baixos). A passageira usa esse ajuste para parecer calma ao ler.
- Limite aceito: com a perna erguida, a coxa pode passar pela frente de casacos e túnicas. Não corrigir com simulação de tecido. O efeito quase não aparece na câmera do jogo e realismo extremo não é o objetivo.
- Para testar sem substituir o personagem atual, crie uma receita com outro ID e aponte `source` para o GLB existente.

A seção seguinte vale para perfis que ainda usam as mãos da Base15.

### Máscara anatômica de pele

[base15_mask.gd](../tools/base15_mask.gd) classifica os vértices pelo osso de maior peso antes dos ajustes do traje. O gerador da base usa essa classificação para ajustar os polegares depois da silhueta, sem deslocar a coxa vizinha. A máscara é calculada durante a geração e a partida carrega a malha já recortada.

- Em `uncovered()`, chame `anatomy.exposed(body, regiões, visible_skin)`. Um único vértice protegido preserva o triângulo inteiro. O predicado espacial acrescenta a margem de pele necessária dentro da roupa. Não recorte a mão por distância à cintura.
- `long` protege mãos e dedos, pescoço e cabeça. O recorte da coroa ocorre separadamente, depois de gerar o cabelo. `short` também protege antebraços e pés, e fixa as mãos durante o ajuste das mangas. Para outra cobertura, selecione regiões conforme o traje.
- `tests/base15_library.gd` verifica os triângulos preservados no recurso final. Confira também a palma em `Celebration` a 36% de frente e os punhos em `Overhand Throw` a 36% e 62% com rotações de 65° e 135°. Verifique atravessamentos de manga e gola separadamente. A máscara protege anatomia, mas não garante o encaixe dos tecidos.

## 4. Reprodução e aceite

Executar na raiz com Godot 4.7.2 e os recursos importados. Substituir `godot` pelo caminho do executável local. Os comandos abaixo reproduzem o australiano. Para outro personagem, trocar o gerador e o identificador depois de `--`.

```powershell
# Somente ao revisar a base
godot --headless --script tools/build_base15.gd
godot --headless --script tests/base15_motion.gd

# Para cada aparência
godot --headless --script tools/build_surfer15.gd
godot --headless --script tests/base15_library.gd -- surfer15
godot --resolution 1040x480 --script tests/surfer15_faces.gd -- surfer15

# Regressões específicas do australiano e do menu
godot --headless --script tests/surfer15_motion.gd
godot --resolution 1280x720 --script tests/fixtures/stadium_portraits.gd
godot --resolution 1280x720 --script tests/fixtures/multiplayer_ui.gd
```

- Verificar o log por falhas de asserção além do código de saída. [base15_library.gd](../tests/base15_library.gd) verifica canais, pesos e montagem e amostra posições em 0%, 50% e 95% de cada clipe. O teste exige pelo menos 43 clipes. Um resultado `PASS` pode coexistir com pele atravessando tecido, textura deslocada ou falha entre amostras. Relatar separadamente os clipes amostrados e as poses inspecionadas visualmente.
- Comparar `tests/<id>-fit.png`, `tests/<id>-faces.png` e `tests/<id>-reactions.png` com a referência. Conferir frente, três quartos, perfil, costas, doze emoções, piscada e boca independente. Inspecionar gola, axilas, mãos, joelhos, barra, solas e acessórios em movimento.
- Comparar o mockup e a captura do jogo lado a lado, na mesma escala. Conferir o penteado nas têmporas e nuca, direção dos fios e reflexos. Repetir com a câmera e iluminação da arena ao integrar a modalidade.
- Registrar o total de triângulos da geração atual. A faixa inicial de 25–37 mil é uma estimativa de produção, sujeita à medição no jogo.
- Para personagens novos, entregar a prancha e os resultados da etapa solicitada. Incluir captura da cena quando houver integração. Para ajustes pontuais, seguir a revisão rápida. Manter capturas de teste e seus arquivos de importação fora do Git. Incluir os arquivos `.uid` dos scripts.

## 5. Variantes por personagem

Planejar inicialmente **duas identidades distintas por modalidade**. Criar um mockup e um GLB por identidade. Aprovar silhueta, roupa, rosto e animações antes de variar. Ajustar a quantidade de paletas e penteados à leitura dos jogadores em duelo e em 3×3. É válido começar só com o original. Para variar cores, reutilizar geometria, máscara de pele, UVs e atlas. Uma peça com outro volume ou cobertura exige novo ajuste.

Para compartilhar cabelo, mapear `hairstyles` por aparência e conferir encaixe nas têmporas, orelhas, nuca e sombra da franja em cada combinação. Ver [Metrô do Japão](#metrô-do-japão) para compatibilidade, sorteio e retratos. Testar combinações fora da prancha separadamente. As três prévias de corpo inteiro na última linha não cobrem todos os penteados.

### Configuração

1. Registrar a identidade e a aparência original no [catálogo](../assets/characters/catalog.json). Em `variant_sets`, usar como chave o ID da aparência. Informar `base15` quando houver recurso modular pronto. O recurso anterior continua disponível para modalidades com o rig anterior.
2. Em `palettes`, colocar `{"id":"original"}` primeiro e usar IDs únicos nas paletas adicionais. Usar cores hexadecimais RGB. Para tingimento simples, usar `tint`. Para o surfista, usar em conjunto `fabric` (fundo da camisa), `flower` (pétalas) e `shorts` (bermuda). O campo opcional `hair` modifica o cabelo. Exemplo simplificado da variante coral

   ```json
   {"id":"coral","fabric":"eb5043","flower":"ffe6ac","shorts":"304e72","hair":"a67546"}
   ```

   Campos opcionais usados pelos personagens de turbante: `vest_tint` tinge só o tecido escuro da peça `Shirt`, `skin_gain` multiplica o tom da pele, `bare_parts` lista as peças com pele pintada (gola e tornozelos) que devem acompanhar esse tom e `brow` define a cor da sobrancelha. Os multiplicadores são a cor desejada dividida pela cor pintada, em sRGB. Em pele escura, conferir olhos e boca em todas as expressões.

3. Para estampas novas, conferir a separação das cores antes de reutilizar [variant_print.gdshaderinc](../scripts/characters/variant_print.gdshaderinc). O perfil atual isola tecido azul-petróleo e pétalas rosadas. Outras estampas podem precisar de máscara própria. O perfil de cabelo Base15 parte de loiro dourado.
4. Para distribuição por posição, ativar `use_variants` e `use_base15` na modalidade modular. Manter NPCs fora da seleção. Passar o índice global e o tamanho da equipe a `Catalog.for_slot(game, team * team_size + index, "playable", team_size)`. A cada volta pela lista de jogadores, a paleta avança conforme a quantidade disponível para cada identidade. Com poucas paletas pode haver repetição. O campo opcional `slot_order_3v3` reorganiza os seis índices para distribuir os originais entre as equipes. Usar cada índice de 0 a 5 exatamente uma vez. Para sortear sem repetir aparência, usar `Catalog.varied_roster(game, count, seed)`, como no Knife Step: todos os personagens aparecem antes de um deles voltar com outra paleta. Para sorteio com `paired_hairstyles`, seguir o fluxo do Japão.
5. Para exibir uma variante modular isolada, atribuir a aparência antes de adicionar a instância à árvore. Os recursos retornados ficam em cache e devem ser tratados como imutáveis.

   ```gdscript
   const Catalog = preload("res://scripts/characters/character_catalog.gd")
   var actor = preload("res://assets/characters/base15.scn").instantiate()
   actor.appearance = Catalog.variant("australian_surfer", "coral", true)
   add_child(actor)
   ```

### Elenco australiano

| Equipe | Posição 1 | Posição 2 | Posição 3 |
|---|---|---|---|
| A | Surfista original | Explorador floresta | Surfista tropical |
| B | Explorador original | Surfista coral | Explorador deserto |

No duelo, os dois originais aparecem. Em 2×2, cada equipe tem as duas identidades em paletas distintas. O menu mantém o surfista original. A corrida usa o surfista e o explorador Base15 nas duas pistas, com as paletas coordenadas e a pose Driving ajustada à montaria. A câmera em primeira pessoa oculta o piloto local. Para reconstruir o explorador a partir de `explorer15_source.glb`, execute `godot --headless --script tools/build_explorer15.gd`. O ajuste dos punhos, da gola e das botas usa as proporções deste GLB. As cores, UVs, sardas e mechas são geradas localmente. Valide com `-- explorer15` após os scripts de teste `base15_library.gd`, `surfer15_faces.gd` e `base15_variants.gd`.

### Metrô do Japão

O menu mantém o terno grafite com franja lateral. O metrô sorteia as aparências no início da partida e em cada revanche. O catálogo combina `playable` com `paired_hairstyles`. Em duelos, os dois jogadores sempre têm roupa e penteado diferentes. As quatro combinações de roupa e cabelo aparecem antes de repetir uma delas com outra cor. No online, o servidor compartilha a semente do sorteio e os assentos ocupados têm prioridade quando os bots estão desativados. As dez combinações vêm dos ternos grafite, azul-marinho e café e das camisas azul e branca com risca lateral ou central. As poses com celular são calculadas uma vez por esqueleto.

Use `Catalog.styled(id,palette,hairstyle)` para obter a aparência com retrato. Os doadores em `hairstyles` precisam compartilhar esqueleto, UVs e tom de pele, pois a sombra da franja faz parte da textura da pele. A paleta pode usar `part_tints` para multiplicar o RGB apenas nas peças indicadas, respeitando a máscara de acabamento.

Após alterar cabelo, rosto ou roupa, execute `godot --resolution 384x384 --script tools/bake_base15_icons.gd -- japanese_suit` e repita com `japanese_shirt`. Cada retrato tem duas células de 96 × 96, com expressão neutra e olhos em X. Confira `tests/character_catalog.gd`, `tests/subway.gd` e `tests/subway_visual.gd`.

### Verificação

```powershell
godot --headless --script tests/character_catalog.gd
godot --resolution 1170x700 --script tests/base15_variants.gd
```

Conferir `tests/surfer15-variants.png` e `tests/kangaroo-variants.png`. A segunda imagem usa os seis atores da partida de teste, reposicionados para inspeção. O teste verifica seleção estável, ausência de repetição, compartilhamento de geometria e independência facial. Comparar ainda estampa, botões, reflexos e leitura das cores de longe.

## Materiais Base15

As receitas em tools/characters controlam os materiais gerados. Após mudar a receita, execute build. Para mudanças apenas no código do shader use check.

- hair_tint é a cor central em sRGB. hair_material aceita root_color, tip_color e shine_color hexadecimais e valores numéricos para fiber_strength, lock_variation, strand_roughness e gloss_strength. Evite copiar o reflexo do loiro para cabelos escuros.
- textiles mapeia os nomes usados em garment para índices. Use 0 para algodão, 1 para linho, 2 para tecido social e 3 para jeans. Exemplo em explorer15.json. A trama procedural perde intensidade à distância.
- O pintor pode sobrescrever finish_mask(label,p,paint) para preservar detalhes. O RGB linear da máscara guarda couro em R, metal em G e borracha em B. Preto permite recoloração, B em 0.5 preserva a cor sem ativar borracha. A máscara usa o mesmo UV da cor com mipmaps, sem separar a malha. Recompile os recursos antigos antes de gerar variantes com o shader novo.
- base15_light.gdshaderinc fornece preenchimento e contorno. Configure a pele por instância na apresentação. As roupas e os cabelos são compartilhados. O material da pele aproxima a dispersão com luz difusa suavizada. Não há simulação volumétrica.
- Para comparar revisões, rode `godot --resolution 800x500 --script tests/base15_materials.gd -- before` na versão inicial e repita sem `-- before` na nova. A captura usa a mesma câmera e compara estúdio, contraluz, estádio e largada. O tempo de quadro cobre 70 amostras após 20 de aquecimento com a largada congelada. Não representa uma corrida completa. Os arquivos tests/material-*.png são locais.
