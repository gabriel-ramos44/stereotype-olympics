# Ambientação do pátio

A cena `scenes/courtyard_blockout.tscn` mantém o piso, limites, coberturas, colisões e marcadores usados pela partida. Sua instância `scenes/environment/courtyard_art.tscn` contém somente apresentação: fachadas, detalhes dos muros, caixas, toldos, caixas d’água, postes e cabos.

Direção: bairro estilizado em areia, terracota e madeira, com pequenos acentos em verde azulado. Volumes altos ficam fora da área jogável. Não cobrir o centro nem estreitar as quatro entradas, as rotas laterais ou os acessos às coletas. Os adereços pequenos permanecem junto ao perímetro, fora da circulação principal. A primeira passagem prioriza silhuetas e leitura; ainda não reproduz o acabamento pintado da referência.

## Fontes
- Kenney Modular Buildings local: janelas, portas e aparelhos de ar-condicionado.
- Street Props pack(PH) local: postes de fiação, barris, vasos e caixas de papelão. Os OBJ possuem escala e pivôs de exportação diferentes; o construtor normaliza as dimensões sem alterar os arquivos originais. Os arquivos e metadados fornecidos no pack são preservados.
- Volumes, molduras, toldos, fiação e caixas d’água simples construídos no projeto, usando materiais compartilhados.

## Edição e reconstrução

As fachadas podem ser movidas como unidades na cena de arte. Suas superfícies são agrupadas por material para reduzir chamadas de desenho, mantendo culling por fachada. Para mudar dimensões, distribuição, paleta ou componentes individuais, editar `tools/build_courtyard_art.gd` e executar o binário da Godot com:

```
--headless --path . --script tools/build_courtyard_art.gd
```

Isso sobrescreve a cena de arte. Não altera as colisões da arena. Cabos e detalhes são estáticos; nada é gerado ou atualizado por frame durante a partida.

Validar com `tests/blockout.gd` (inícios, conexões, entradas e coletas), `tests/courtyard_art.gd` (separação de colisão e vista de apresentação) e testes de combate/equipes. As capturas ficam em `tests/` e não devem ser versionadas.
