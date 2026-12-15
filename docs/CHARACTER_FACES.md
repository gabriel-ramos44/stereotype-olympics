# Expressões e bocas dos personagens

O modelo, esqueleto, UVs e skin originais permanecem compartilhados. `CharacterAppearance` define as texturas, a região UV e os mapeamentos dos atlas. Cada personagem tem um `FacialPose` com seu próprio material e estado; texturas e shader são compartilhados.

As aparências agora usam base corporal e roupa separadas. Consulte [CHARACTER_SKINS.md](CHARACTER_SKINS.md) para os arquivos em `assets/characters/layers/`, o campo opcional `clothing_texture`, as combinações e os guias UV. As texturas completas citadas abaixo são as fontes preservadas; os recursos atuais apontam para as camadas extraídas delas.

## Formas disponíveis

`Appearance.FaceExpression` mantém os quatro valores antigos (NEUTRAL, BLINK, IMPACT, FOCUSED) e acrescenta HAPPY, ANGRY, SURPRISED e WORRIED. Os valores antigos não foram renumerados.

| Boca | Uso visual previsto |
|---|---|
| `CLOSED` | Repouso e pausas |
| `SOFT` | Entreaberta, fala suave |
| `OPEN` | Fala normal |
| `WIDE` | Grito, susto ou risada |
| `ROUND` | Formato de O/U |
| `TEETH` | Boca larga com dentes, E/I ou sorriso |

Essas seis formas são poses cartunescas, sem sincronização fonética ou reprodução de fala automática nesta etapa.

## Uso

Na Índia, o componente `actor.face` continua recebendo os eventos de combate. Para definir manualmente uma emoção e variar a boca sem trocar olhos/sobrancelhas:

```gdscript
const Appearance = preload("res://scripts/characters/character_appearance.gd")

actor.face.set_expression(Appearance.FaceExpression.HAPPY)
actor.face.set_mouth(Appearance.Mouth.OPEN)
actor.face.set_mouth(Appearance.Mouth.CLOSED)
actor.face.clear_mouth() # Volta à boca padrão da expressão atual.
```

No subway, os mesmos métodos estão em `participant.presentation` e na apresentação do passageiro. `set_face(frame)` permanece compatível com os eventos existentes. Alterações de expressão preservam a boca definida explicitamente até `clear_mouth()`. Impacto, desmaio e reset limpam essa substituição; personagens derrotados não recebem pedidos de boca falante.

O piscar da Índia preserva a boca explícita e retorna à emoção anterior. Os eventos de foco continuam selecionando neutro/concentrado, e o impacto mantém a prioridade e recuperação existentes. Não foram adicionados novos gatilhos de gameplay para as quatro emoções extras.

## Assets e compatibilidade

- `assets/characters/faces/coordinated-expressions.svg`: atlas antigo completo, preservado como compatibilidade.
- `assets/characters/faces/indian_male/features.svg`: oito quadros de olhos, sobrancelhas e bigode, sem boca.
- `assets/characters/faces/japanese_male/features.svg`: oito quadros sem bigode e com sobrancelhas mais finas, coordenados com a nova skin.
- `assets/characters/faces/shared/mouths.svg`: seis bocas transparentes compartilhadas nas mesmas coordenadas faciais.
- `assets/characters/appearances/indian_male.tres`: configura o atlas de oito quadros, o atlas de bocas e suas combinações padrão.

Cada célula usa as mesmas proporções de 132×104 do atlas original. A camada de boca é composta antes dos traços faciais, preservando a sobreposição do bigode. O shader mantém `face_region` e a base facial limpa existentes.

`mouth_frames` mapeia os seis nomes semânticos para os quadros físicos do atlas de boca; `default_mouth_shapes` escolhe a boca padrão de cada quadro físico de expressão. Esses índices pertencem ao recurso da aparência, nunca ao controlador do personagem. Aparências sem `mouth_atlas` continuam usando o atlas de rosto completo, sem a camada adicional. Novas skins devem fornecer seus atlas coordenados e sua base facial limpa, sem modificar o modelo compartilhado.

## Validação

A variação `assets/characters/appearances/japanese_male.tres` configura as oito emoções e seis bocas para `faces/japanese_male/skin-clean.png`. Essa versão corrige o posicionamento da gola/gravata e fecha o paletó, com calça e sapatos escuros. Como a textura contém o traje completo e o rosto limpo, ela atende aos dois campos de textura, sem cópia adicional. A textura fornecida `japanese-male-clean-face.png` permanece intacta como referência; o prompt da edição está em `faces/japanese_male/skin-clean-prompt.txt`. Modelo, esqueleto e UVs permanecem compartilhados.

Os atlas específicos ficam em uma pasta por aparência; formas reutilizáveis ficam em `shared`. As texturas-base existentes e o atlas legado mantêm seus caminhos para preservar compatibilidade. O minigame do subway usa a aparência japonesa por padrão para participantes e passageiro; a Índia mantém sua aparência original. Para usá-la, atribuir `japanese_male.tres` à propriedade `appearance` antes de adicionar o personagem à árvore.

A suíte `faces` também instancia as duas aparências juntas e gera capturas `face-japanese-expression-0` até `7` e `face-japanese-mouth-0` até `5`, verificando independência dos estados e compartilhamento das bocas.

```powershell
./tools/run_tests.ps1 -Tests faces,subway,subway_visual,smoke,teams,ui
```

`faces` gera capturas locais das quatro expressões novas e dos três pares de bocas, verifica independência de materiais, combinações de boca/emoção, retorno após piscar, prioridade de impacto/derrota, mapeamento por aparência e fallback legado. `subway` verifica os mesmos controles de boca na apresentação sentada, com reset e desmaio. As imagens `tests/face-*.png` e seus imports não são versionados.

Os novos atlas permanecem locais, de acordo com a política atual de não commitar assets; precisam acompanhar o projeto ao executar em outra instalação.
