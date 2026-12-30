---
name: base15
description: Cria, adapta e revisa personagens modulares Base15 de Stereotype Olympics. Use para mockups do HY3D.dev, GLBs, encaixe de roupas, texturas, cabelo, máscaras, variantes e validação visual. Não usar para HUDs ou mecânicas.
---

# Personagens Base15

Na raiz do projeto, entre na etapa solicitada. Preserve o trabalho aprovado. Use apenas a receita em tools/characters/<id>.json, a seção necessária de docs/CHARACTER_BASE15.md e o código da peça em questão. Não dependa de conversas anteriores. Prefira a prancha e o resumo de testes a logs completos.

## Revisão rápida de personagem existente

1. Trabalhe em um personagem e uma região por vez. Consulte **Revisão rápida** no guia. Use a captura atual ou rode `./tools/character.ps1 -Id surfer15 -Mode review` com o ID da receita. Guarde o antes fora do Git.
2. Confira a dobra de perfil e identifique qual malha está visível. Corrija o encaixe no perfil, a cor no pintor ou a deformação nos pesos. Preserve os demais personagens. Para escolher um exemplo, consulte **Referências por peça**.
3. Rode `build` para regenerar a aparência ou `check` se só mudou shader ou catálogo. Compare o mesmo detalhe em repouso e movimento, dos dois lados da junção. Entregue só a evidência relevante e o resultado dos testes. Termine aqui.

## Conceito

Execute `./tools/character.ps1 -Id base15 -Mode reference`. Inspecione tests/base15-reference.png e docs/visual/menu-concept.png. Use a skill imagegen com essas referências de proporção e estilo. Uma figura frontal inteira em pose A idêntica à base, luz neutra, braços separados, mãos livres, pés visíveis, fundo liso e sem texto. Para o GLB do HY3D.dev, prefira rosto liso sem traços, mantendo cabelo, contorno da cabeça e orelhas. Para apresentação, mantenha o rosto gráfico. Respeite a preferência explícita do usuário. Salve em docs/visual. O usuário converte no HY3D.dev e fornece o GLB. Não envie arquivos ao site nem instale geradores locais.

Simplifique detalhes pouco visíveis que confundam os limites das peças, como um cinto quase coberto. Preserve os elementos pedidos e os que definem a identidade.

## Importação e acabamento

1. Substitua `novo15` por um ID ASCII minúsculo livre. Para uma nova fonte rode `./tools/character.ps1 -Id novo15 -Mode new -Source 'C:/caminho/modelo.glb' -Profile long`. Para uma existente use inspect. Preserve as fontes. Se houver várias malhas, trate as peças separadamente.
2. Edite a receita. long parte de mangas compridas, calça e botas. short parte de camisa, bermuda e pés descalços. Ajuste yaw em graus para frente +Z, height, width, depth e concept relativo à raiz. Os cortes são calibrados nos australianos. Para roupa diferente, estenda o perfil em tools/characters e informe o nome em profile, sem alterar o traje já aprovado.
   Para roupas, mãos e antebraços, use o método aprovado em **Superfície contínua do GLB** no guia: estenda whole_long (mangas compridas, exemplo whole_shirt) ou consulte whole_surf (mangas curtas). Não recorte o GLB em peças nem acrescente mãos da Base15 ou golas inventadas. Para converter um personagem existente, trabalhe em um ID temporário com `source` na receita e substitua o atual só após aprovação visual com imagens simples de antes e depois.
3. Comece com paint plain e cores hexadecimais, hair side_part ou quiff e hair_tint. Para personalizar use o prefixo de tools/<prefixo>_textures.gd ou tools/<prefixo>_hair.gd em paint ou hair. Preserve esqueleto, UVs, pesos da base, atlas e estados faciais por instância.
4. Rode `./tools/character.ps1 -Id novo15 -Mode build`. Inspecione tests/<id>-review.png. Confira decote e nuca, punhos, cintura, tornozelos, solas, sobrancelhas e direção das mechas. Amplie as junções suspeitas conforme **Revisão rápida**. A amostragem dos clipes não detecta invasões visuais.
5. Para variantes, registre variant_sets em assets/characters/catalog.json com base15 apontando ao .res, original primeiro e paletas conforme a modalidade. Para compartilhar penteados compatíveis consulte **Variantes por personagem** no guia. Informe a chave em catalog na receita e rode check. Integre ao jogo apenas quando pedido, pelo catálogo, testando a cena real em duelo e 3×3.
6. Entregue a prancha, resultados e limitações em português. Diferencie amostragem numérica e inspeção visual. Não versione capturas nem .png.import. Inclua os .gd.uid.

## Materiais
Consulte a seção Materiais Base15 de docs/CHARACTER_BASE15.md para hair_material, textiles e finish_mask. Separe metais, couro e borracha da área tingida. Ao ajustar shaders, salve a referência com tests/base15_materials.gd antes de editar e compare depois na mesma resolução. Valide também as variantes.
