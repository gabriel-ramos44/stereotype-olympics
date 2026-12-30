# Skins e roupas em camadas

Para personagens novos com roupas em 3D, siga o [fluxo Base15](CHARACTER_BASE15.md). Esta página descreve o sistema anterior de camadas 2D.

O modelo `assets/reanimated-char/character-medium.glb`, seu esqueleto e seus UVs não foram alterados. A composição é feita no mesmo shader e na mesma malha; acrescenta uma amostra de textura quando existe roupa, sem acrescentar um material ou chamada de desenho por peça.

## Arquivos preparados

- `assets/characters/layers/indian_male/body.png` e `japanese_male/body.png`: base corporal opaca, com identidade da cabeça e pele nas regiões expostas.
- `assets/characters/layers/indian_male/clothing.png` e `japanese_male/clothing.png`: vestuário RGBA, incluindo sapatos. Alpha zero revela a base corporal, não torna a malha invisível.
- `assets/characters/templates/uv-regions.svg` e `.png`: guia colorido com nomes das regiões e contorno real dos UVs.
- `assets/characters/templates/uv-wireframe.svg` e `.png`: contorno dos triângulos extraído da malha, com fundo transparente para sobrepor no editor de imagens.
- `assets/characters/templates/clothing-blank.png`: tela transparente de 1024×1024 para uma roupa nova.

As skins completas originais permanecem intactas. As novas camadas foram obtidas por recorte, seleção de pixels e preenchimento, sem IA. Áreas corporais antes cobertas não contêm detalhes recuperáveis: receberam um tom amostrado da própria skin. Isso basta para o peito exposto deste teste; roupas que descubram grandes regiões do corpo podem exigir pintura de sombras e detalhes.

## Referência de posições

Origem no canto superior esquerdo. Os limites abaixo são áreas aproximadas do atlas, **não** silhuetas exatas dos UVs. Use o wireframe como referência para costuras e bordas. Coordenadas normalizadas são independentes da resolução; multiplique X pela largura e Y pela altura da imagem. Nunca reposicione ou redimensione uma ilha isoladamente.

| Informação | Região normalizada aproximada | Referência em 1024×1024 |
|---|---|---|
| Cabeça e cabelo | X 0–0,625; Y 0–0,477 | X 0–640; Y 0–488 |
| Região facial do shader | X 0,249023–0,377930; Y 0,177734–0,279297 | X 255–387; Y 182–286 |
| Tronco e mangas | X 0–0,60; Y 0,477–1 | X 0–614; Y 488–1024 |
| Centro da gola frontal | X ≈0,315; Y ≈0,735 | X ≈323; Y ≈753 |
| Mãos | Lado direito; X 0,805–1, Y 0,13–0,745, com extensão à esquerda abaixo de Y 0,512 | X 824–1024; Y 133–763 |
| Calça | X 0,60–1; Y 0,745–1 | X 614–1024; Y 763–1024 |
| Sapatos | X 0,625–0,805; Y 0–0,512 | X 640–824; Y 0–524 |
| Solas dos sapatos | Duas ilhas no topo direito; X ≈0,65–0,95; Y ≈0,05–0,12 | X ≈666–973; Y ≈51–123 |

O tronco não é um desenho frontal de camiseta ocupando toda a metade inferior esquerda: há regiões de frente, costas, mangas e junções. Uma gola desenhada no topo desse retângulo aparece nos lugares errados. Compare a gola do traje indiano ou do terno corrigido com os triângulos do guia. Preserve uma pequena margem de cor além dos contornos das ilhas para evitar linhas nas costuras.

## Criar uma identidade

1. Copiar uma `body.png` compatível. Manter a mesma proporção quadrada e as posições normalizadas.
2. Pintar a pele de cabeça, pescoço, mãos e regiões sob as roupas com o mesmo tom. A base deve ser opaca, inclusive onde uma roupa poderá expor o corpo.
3. Manter o rosto limpo na região facial. Não pintar olhos, sobrancelhas ou boca fixos; os atlas de expressão fornecem esses traços. Cabelo e nariz pertencem à base.
4. Criar ou reutilizar atlas coordenados com essa identidade, conforme `CHARACTER_FACES.md`.

## Criar uma roupa

1. Abrir `clothing-blank.png` e sobrepor `uv-wireframe.png` como guia. As roupas prontas também servem como molde.
2. Pintar apenas tecido e calçados. Peito exposto, mãos e outras aberturas ficam com alpha zero; não pintar a pele de quem modelou a roupa nesses recortes.
3. Exportar PNG RGBA quadrado, com o guia oculto. Manter o rosto/cabelo transparentes e a roupa opaca onde deve cobrir a pele. Alpha parcial pode suavizar uma borda, mas não deve cobrir grandes regiões com tecido semitransparente.
4. Atribuir a textura a `CharacterAppearance.clothing_texture`. `skin_texture` e `clean_face_texture` usam a base corporal preparada; atlas, região facial e mapeamentos continuam pertencendo à identidade.

Para combinar sem modificar o recurso compartilhado:

```gdscript
var appearance = preload("res://assets/characters/appearances/japanese_male.tres").duplicate()
appearance.clothing_texture = preload("res://assets/characters/layers/indian_male/clothing.png")
character.appearance = appearance # Antes de adicionar o personagem à árvore.
```

Aparências antigas com `clothing_texture = null` continuam usando sua skin completa. A configuração dos dois minigames mantém seus trajes originais; combinações cruzadas são demonstradas no teste, sem sorteio de roupas ou menu novo.

## Reconstrução e validação

A variação `assets/characters/outfits/formal_shirt/clothing.png` combina camisa social azul-clara de gola fechada, botões, bolso, punhos e calça/sapatos escuros. Foi criada com `image_gen`, usando o guia UV como referência; o prompt está na mesma pasta. `assets/characters/appearances/japanese_male_shirt.tres` permite selecioná-la sem substituir o terno padrão. O traje também funciona na identidade indiana.

Essa textura é um asset independente e não é sobrescrita pelo extrator de camadas. Os participantes do subway alternam entre terno (slots 0, 2 e 4) e camisa (slots 1, 3 e 5), mantendo a escolha no replay. As capturas `tests/face-formal-shirt-*.png` mostram frente, perfil e costas nas duas identidades.

A passageira central usa `assets/characters/appearances/japanese_female.tres`: identidade feminina adulta com cabelo preto curto, atlas próprio de oito expressões em `faces/japanese_female/features.svg`, seis bocas compartilhadas e uma blusa lilás de gola arredondada com calça escura, em `outfits/lavender_blouse/clothing.png`. Sua base está em `layers/japanese_female/body.png`, com franja contínua, sem entrada lateral. O prompt original e o ajuste da franja (`prompt-fringe.txt`) acompanham a base; o traje tem seu próprio `prompt.txt`. O cabelo anterior foi preservado em `body-side-fringe.png`. Essa base e o traje permanecem independentes do extrator das duas skins anteriores. Modelo, esqueleto, UVs, animações e regras são os mesmos. `faces` gera close-ups `face-japanese-female-expression-0` até `7`; `subway_visual` confere a composição e as ações no vagão.

```powershell
./tools/build_character_layers.ps1
& $env:GODOT_BIN --headless --path . --editor --import --quit
./tools/run_tests.ps1 -Tests faces,subway,subway_visual,smoke,teams,ui
```

O wrapper PowerShell adiciona os rótulos ao PNG com a biblioteca gráfica nativa do Windows, porque o rasterizador SVG da Godot omite texto. O extrator GDScript também pode ser executado diretamente em outras plataformas, gerando o SVG com texto e o PNG com o contorno, sem rótulos.

O extrator tem recortes específicos para as duas fontes atuais. Não é um segmentador universal: novas roupas devem ser preparadas no editor de imagens seguindo o guia. Ele sobrescreve apenas suas saídas em `layers/` e `templates/`; não edite essas saídas à mão se pretende reconstruí-las. Guarde novas criações em outro diretório.

O teste `faces` confere os materiais independentes, ausência de mutação das aparências compartilhadas, transparência no peito e renderiza as quatro combinações: indiano/roupa indiana, japonês/terno, indiano/terno e japonês/roupa indiana. Capturas de frente, perfil e costas ficam localmente em `tests/face-outfits-swapped-*.png`. Conferir também gola, punhos, cintura e leitura das expressões.

Assets e capturas permanecem locais, conforme a política atual de versionar apenas código e documentação. As texturas precisam acompanhar o projeto para executar em outra instalação.
