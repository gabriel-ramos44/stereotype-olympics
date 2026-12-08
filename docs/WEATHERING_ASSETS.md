# Texturas e desgaste estático

As imagens em `assets/environment/weathering/` foram criadas com a ferramenta integrada de geração de imagens. Os originais do pack permanecem intactos.

- `ground_tiles_12_dusty.png`: edição da base de cor original de Ground Tiles 12. Substitui a textura anterior no mesmo material opaco; normal GL existente continua com intensidade 0.35. Importação limitada a 1024 e mipmaps habilitados.
- `plaster_dusty.png`: reboco areia com poeira e manchas mais intensas na faixa inferior. Usado diretamente nos muros, sem transparência. UV 3×2 compensa o desdobramento padrão das seis faces do BoxMesh. Importação limitada a 1024 e mipmaps habilitados.

`tools/bake_facade_weathering.gd` usa o reboco como referência para gravar tons discretos na base das fachadas durante a reconstrução. Só modifica cores dos vértices de reboco claro; UVs, vidros, madeira e toldos são preservados. Os materiais usam a paleta original compartilhada com multiplicação por cor de vértice, sem outra leitura de textura de sujeira durante a partida. A variação muda de acordo com a posição da fachada.

Não há decals, planos transparentes, shaders de ruído, processamento por frame ou alterações de colisão. A vista `tests/courtyard_art.gd` manteve 671 chamadas de desenho antes/depois. Isso não constitui medição de FPS: existe memória adicional para a textura dos muros e cores de vértice. Reconstruir com o procedimento de `docs/MAP_ART.md`.

## Prompts utilizados (ferramenta integrada)

### Piso — edição

Edit target: supplied seamless game ground albedo texture. Produce a subtly weathered, dusty dirtier sibling preserving EXACT stone positions, silhouettes, size and original edge pixels so existing normal map remains compatible and tiling remains seamless. Keep stylized hand painted low contrast tan/orange earth and muted stones. Add restrained irregular dry brown dust stains, ingrained darker dirt in gaps, scuffed desaturated stone surfaces. Reduce bright orange saturation slightly. No new rocks, geometry, cast shadows, lighting gradients, objects, text or transparency. Flat orthographic 2D PBR base color only. Output square 1024x1024.

### Reboco — geração

Create a square 1024x1024 opaque tileable-in-X ONLY game wall plaster albedo texture. Flat orthographic 2D hand-painted stylized plaster, matte warm sandstone beige/ochre compatible with simple Kenney modular urban buildings. Upper 65 percent very restrained pale sand plaster with subtle mottling and few rubbed faded patches. Bottom 25 percent visibly dustier darker warm brown with irregular uneven softly feathered ground grime reaching different heights, a few subtle short moisture streaks, not a straight horizontal stripe. No stones, bricks, windows, doors, graffiti, objects, perspective, shading, highlights, cast shadows, text, border, or transparency. Dirt is baked into the RGB pigment itself, not an overlay. Medium-low contrast readable from a third person camera, broad tasteful shapes, no photographic high frequency grunge. Left and right edges seamlessly match. Upper edge pale clean beige; lower edge brown dust.
