# Catálogo de personagens

Fonte de elenco: `assets/characters/catalog.json`. O carregador
`scripts/characters/character_catalog.gd` lê uma vez, mantém os recursos compartilhados
e retorna uma cópia dos metadados. Não alterar as aparências retornadas; duplicar
o Resource antes de personalizar uma instância.

## Estrutura

Para configurar paletas, a seleção 3×3 e a prévia das variantes, consulte [Variantes por personagem](CHARACTER_BASE15.md#5-variantes-por-personagem).

- `identities`: nacionalidade, descrição, base corporal limpa e atlas de oito expressões.
- `outfits`: roupa independente RGBA, nacionalidade de referência e descrição.
- `appearances`: combinação aprovada de identidade/roupa e recurso `.tres`.
- `games`: cenas, elenco jogável, NPCs por papel e contexto provisório.
- `generation`: modelo compartilhado, guias UV, requisitos e modelo para entradas futuras.

Nacionalidade pertence ao conteúdo visual, não ao controle ou à equipe.
`is_player` continua indicando controle local; `team_id` indica aliança.
Os slots alternam deterministicamente pelo elenco e mantêm a aparência no replay.
No metrô, a passageira feminina permanece NPC e usa a versão Base15, registrada em
`variant_sets` como `japanese_passenger`. A aparência antiga, `japanese_female`, continua
no catálogo como disponível para futuros elencos jogáveis.

Índia: identidade original e astro de Bollywood; roupa branca/verde e kurta
laranja com bordado dourado. Japão: funcionário de terno, camisa social e passageira
de blusa lilás, além de um novo participante com cabelo preto repartido ao meio.
Austrália: surfista loiro de camisa tropical e explorador ruivo de camisa cáqui,
ambos descalços. Vietnã: vendedor de franja curta e camisa verde com lenço vermelho,
e passageiro urbano de cabelo lateral com blusa índigo inspirada no áo bà ba.
Esses são arquétipos visuais do jogo, não uma lista exaustiva
da diversidade de cada país.

Street Crossing usa o elenco vietnamita para corredores e pilotos de scooter,
conforme a ambientação comercial documentada em STREET_CROSSING.md.
O elenco inclui oito combinações extras: os dois rostos vietnamitas com camisa
social azul, terno escuro, camisa cáqui/calça verde-oliva e camisa tropical/calça
azul-marinho. As roupas são compartilhadas com as aparências japonesas e australianas;
as versões cáqui e tropical usam sapatos. Os recursos de rosto e expressão permanecem
da identidade vietnamita. Os dois slots iniciais conservam as roupas verde e índigo.
Todos os presets ficam disponíveis no elenco; com equipes de três, os seis primeiros
slots exibem seis combinações distintas.
Os veículos japoneses não estabelecem a nacionalidade dos participantes.
Push é a arena compartilhada de testes, sem cena independente atual.
Course e Circuit são mapas do mesmo elenco australiano.

## Acrescentar uma skin

Knife Step é o protótipo do minigame da Inglaterra. Seu elenco mantém as aparências
originais e acrescenta dois britânicos: cabelo cacheado com conjunto esportivo teal/dourado,
e touca kufi de tricô com camisa creme bordada e calça azul-marinho.
O catálogo separa nacionalidade (`GB`), origem cultural (`heritage`) e religião
(`religion`), campos opcionais e independentes. O tom cartunesco está nas roupas
e penteados. Não há alteração de regras ou comportamento conforme esses metadados.
Texturas e prompts em `generated/british_*/` e nos diretórios dos dois trajes.
`catalog_visual` renderiza frente, perfil, costas e oito expressões dessas identidades.

1. Criar um ID estável e registrar a proposta como `planned`, usando
   `generation.future_entry_template`. Incluir referências e prompt.
2. Gerar a textura com os guias e uma referência existente, sem mover ilhas UV.
   Guardar o original e o prompt exato ao lado do asset.
3. Preparar base opaca com rosto limpo e roupa RGBA separada; fornecer oito
   expressões coordenadas e seis bocas compatíveis. Não pintar traços animados na base.
4. Criar `.tres` com `character_appearance.gd`, cadastrar identidade, roupa e
   combinação aprovada. Adicionar o ID ao elenco desejado.
5. Validar na Godot frente, perfil, costas, costuras, gola, mãos, calçados,
   expressões e independência de materiais. Só então marcar `ready`.

As identidades e roupas novas foram geradas com o tool embutido
`image_gen`. Prompts em `generated/<id>/prompt.txt` e
`outfits/<id>/prompt.txt`; ajustes de cobertura ficam em `repair-prompt.txt`.
As correções australianas usam `hair-v2-prompt.txt` e `barefoot-prompt.txt`.
As bases das identidades geradas são preparadas pelo script offline
`tools/prepare_catalog_skins.gd`, que conserva o original e extrai cabeça/mãos
nas coordenadas existentes. O extrator antigo não sobrescreve esses diretórios.
Os atlas vetoriais derivam do atlas japonês existente com cores de cabelo e
espessura de sobrancelhas coordenadas com cada nova identidade.

## Validação

```powershell
./tools/run_tests.ps1 -Tests character_catalog,outfit_regions,catalog_visual,faces,teams,subway,subway_visual,street,street_visual,kangaroo_visual
```

`character_catalog` verifica recursos, referências, mínimo de duas identidades e
duas roupas por nacionalidade, seleção estável e materiais independentes.
`catalog_visual` renderiza nove identidades, frente/perfil/costas e oito expressões.
Capturas em `tests/catalog-*.png` permanecem locais.

A composição de roupa protege as regiões UV da cabeça e mãos no shader:
padding de calçados não pode pintar uma faixa na emenda traseira do cabelo.
`outfit_regions` renderiza roupa propositalmente opaca sobre toda a textura
e verifica pixels da cabeça, mãos, camisa, calça e sapatos.
As roupas australianas usam `barefoot.png`, com calçados e solas transparentes;
a base opaca mantém a cor de pele nos pés, preservando a malha compartilhada.
As versões anteriores com sapatos foram preservadas como referência.
`catalog_visual` inclui um close-up traseiro/superior dos australianos.
Também renderiza as dez combinações vietnamitas de frente, perfil e costas
em `tests/catalog-vietnamese-wardrobe-*.png`.
