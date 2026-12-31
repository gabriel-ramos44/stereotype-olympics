# Stereotype Olympics — protótipo Índia

Para criar personagens, consulte o [fluxo de produção Base15](docs/CHARACTER_BASE15.md).

Percurso original do canguru: abrir `scenes/kangaroo_course.tscn` e usar **F6**. Movimento arcade, 40 saltos em cinco trechos progressivos e câmera alternável com **V**. Detalhes em [docs/KANGAROO_COURSE.md](docs/KANGAROO_COURSE.md).

Novo blockout de travessia: abrir `scenes/street_crossing.tscn` e pressionar **F6** para testar **Street Crossing**, com câmera isométrica fixa, personagens orientados pelo movimento, 47 metros de percurso em dois trechos de seis faixas, carros e scooters com modelos locais e ativação do trânsito por proximidade dos participantes e empurrão/pegada. Consulte [docs/STREET_CROSSING.md](docs/STREET_CROSSING.md).

Abra `project.godot` na Godot 4.7.2. F5 abre o menu de playtest multiplayer e prática offline. F6 na cena `scenes/india.tscn` inicia diretamente a modalidade da Índia. Veja [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md) para criar uma sala e testar pela rede.

Segundo minigame: abra `scenes/japan_subway.tscn` e pressione **F6** para testar **Candid Commute**, uma disputa de fotos de expressões engraçadas no vagão com um jogador local e até cinco bots. A Índia continua sendo a cena inicial. Controles, parâmetros e limites do protótipo em [docs/JAPAN_SUBWAY.md](docs/JAPAN_SUBWAY.md).

## Controles
- WASD: mover; mouse: orientar a câmera e o lançamento.
- Segurar botão esquerdo: carregar força; soltar: lançar um cocô cartunizado.
- Shift: sprint para frente. Ctrl: agachar; Ctrl durante sprint: deslizar.
- Q/E: esquiva à esquerda/direita. Alt + WASD: rolamento; Alt sem direção: rolar para trás.
- Espaço: pular. Esc: liberar cursor; clique: recapturar. R: reiniciar.

O medidor curvo aparece somente durante o carregamento; não há prévia da trajetória. A força cresce por 1,15 s, de 9 a 23 m/s. A gravidade de 18 m/s² faz o projétil subir e cair; mirar mais alto aumenta o arco. O adversário se desloca e lança cocôs cartunizados de volta, sem perseguir automaticamente o jogador com os projéteis. Três acertos encerram a rodada. Obstáculos bloqueiam lançamentos.

## Organização
- `scripts/india.gd`: coordenação da partida, câmera, carregamento e ligação com o HUD.
- `scripts/actor.gd`: execução de movimento, animações, vida e munição; decisões de IA em opponent_controller.gd.
- `scripts/projectile.gd`: projétil cartunizado, integração balística e colisão contínua por movimento varrido.
- `tests/smoke.gd`: validação de força, colisão com adversário, exclusão do lançador e vitória.

Personagens: character-medium de `assets/reanimated-char` com a skin indian-male-1 preservada e animações Cinevva. Caminhada, jogging e agachamento em oito direções, sprint, salto/aterrissagem, Overhand Throw, Hit Chest, Death 01 e Celebration. Aceleração, frenagem e controle aéreo usam velocidades físicas; transições têm crossfade e a cadência acompanha a velocidade. O projétil é liberado 0,42 s após iniciar o arremesso; um impacto interrompe a preparação. A versão inicial usava um blockout estrutural neutro, sem ambientação. Os assets Kenney permanecem disponíveis para uma etapa posterior.

O exemplo FPS fica preservado em `project-examples`, excluído da importação do projeto principal por `.gdignore`. O controle WASD/mouse e o salto seguem essa referência; o lançamento usa um projétil físico próprio em vez do raycast instantâneo do FPS. Licenças dos assets permanecem nas pastas originais.

Teste (use o caminho do executável disponível na máquina):
`Godot_v4.7.2-stable_win64_console.exe --headless --path . --script tests/smoke.gd`

Teste dos controles e transições (com janela, pois o modo headless não captura o mouse):
`Godot_v4.7.2-stable_win64_console.exe --path . --script tests/movement.gd`



## Movimentação evasiva
- Q/E usam Dodge Left/Right durante 0,38 s (~4 m). Rolamento usa Roll durante 0,62 s (~5 m). O deslize usa Slide Start → Slide → Slide Exit, com 0,78 s de deslocamento e desaceleração.
- As três manobras compartilham uma recarga que termina 0,9 s após a duração nominal; sem indicador permanente de recarga no HUD. São iniciadas no chão, fora do carregamento/arremesso ou reação a impacto. Receber um impacto interrompe a manobra; não há invulnerabilidade.
- Rolamento, deslize e agachamento reduzem a cápsula para 0,95 m. A cápsula volta a 1,8 m somente quando há espaço para levantar. Movimento usa move_and_slide, sem teletransporte ou deslocamento duplicado por root motion.
- O salto aceita comando até 0,12 s antes de aterrissar e até 0,10 s depois de sair de uma borda. A câmera acompanha suavemente a postura baixa.
- Foram escolhidas as versões sem Root Motion de Dodge/Roll, para que a física controle a distância. Animações de escalada, natação e wall run ficam reservadas para cenários que suportem essas ações. A IA mantém a movimentação atual.

Validação das manobras com janela:
`Godot_v4.7.2-stable_win64_console.exe --path . --script tests/mobility.gd`

## Interface
HUD mínimo inspirado no Wii Sports / Frutiger Aero: três corações do jogador local sobre vidro translúcido, medidor de força curvo contextual com progressão verde/amarelo/laranja/vermelho e mira discreta. Vida inimiga, placares, títulos, comandos permanentes, painel de esquiva e trajetória foram removidos. Resultado translúcido com replay ao final.

As regras para interfaces futuras estão em `docs/UI_GUIDELINES.md`, referenciadas em `AGENTS.md`. Tema em `scripts/ui/sports_theme.gd`; HUD em `scripts/ui/match_hud.gd`. Teste com janela: `Godot_v4.7.2-stable_win64_console.exe --path . --script tests/ui.gd`.

## Phantom Camera
Plugin instalado em `addons/phantom_camera`, habilitado no editor. Versão fixada: 0.12.1.1 (tag oficial v0.12.1.1, commit eca3b05). Licença MIT preservada em `addons/phantom_camera/LICENSE`. Fonte: https://github.com/ramokz/phantom-camera . O GitHub classifica a versão como release sem prerelease; a loja a sinaliza como instável.

A câmera de gameplay continua controlada pelo código existente de mira/colisão em `scripts/india.gd`. O plugin está disponível para criar PhantomCamera3D/PhantomCameraHost e migrar as câmeras em uma alteração posterior; instalar o plugin não substitui automaticamente Camera3D.

## Versionamento
Git na branch main, com Git LFS para modelos 3D. Consulte docs/VERSION_CONTROL.md para clonagem, commits e backup remoto.


## Combat polish
Throws release from the animated right hand after the wind-up; nearby walls block release instead of allowing a projectile to spawn through geometry. The opponent repositions at medium range, varies launch arcs and timing, checks cover before throwing, and occasionally dodges a visibly charged throw. It does not inspect future projectile paths or dodge every attack.

Projectile contacts in the upper 28% of the current character capsule count as head impacts. They use Hit Head and a short, decaying camera rotation shake for the local player. Damage stays at one heart. Adjust `hit_shake_strength` on IndiaArena (0 disables it). Shake never changes the stored mouse yaw/pitch. Impact splashes include a temporary surface mark. Lighting uses a more neutral sun/ambient balance to avoid clipping the courtyard colors. No audio or pause changes were made.

Verification: `tests/smoke.gd` (ballistics), `tests/combat_polish.gd` (hand release, head impacts and shake recovery, AI decisions), `tests/movement.gd`, `tests/mobility.gd`, and `tests/ui.gd`. Run movement/UI checks with a window. The camera still uses the existing controller; Phantom Camera remains installed for a future migration.

## Limited ammunition
Both actors start with 4 charges and can carry up to 5. A charge is consumed on release, including a throw blocked by nearby cover. Interrupting the wind-up does not consume it. Empty actors recover exactly one charge after 5 seconds and can still move, jump and evade. Five small poop icons below the hearts show local ammo: filled when available, faded outlines when spent. A subtle English countdown appears only when empty. Both icon rows share the glass capsule styling.

Three exposed supply pickups at (0, -10), (0, 10) and (0, 0) grant up to 2 charges on contact. A collected basket respawns after 8 seconds; full actors leave it available. Collection is atomic, shared between both participants and checked again on respawn. Pickups share the thrown projectile silhouette at 2.5× scale, rotate and bob gently. During cooldown they stay visible at 22% opacity without shadows, returning opaque when available. The AI prioritizes an available station with one charge or less and uses short obstacle probes while moving. This is local obstacle steering, not a full navigation mesh. Supplies and emergency timers stop when the round ends. No power-ups, audio or pause changes are included in this first stage.

Run `tests/ammunition.gd` for consumption, canceled throws, emergency recovery, caps, shared pickup lifecycle and AI collection. Existing UI and mobility checks also pass with the new mechanics.


## Code organization
- `india.gd`: composition root, round lifecycle, input/camera and world services.
- `actor.gd`: shared character action execution, movement, health and ammunition. Typed signals report changes, hits, defeat and releases.
- `opponent_controller.gd`: per-opponent decisions, targets, resupply and local obstacle steering. The actor executes its chosen actions.
- `india_environment.gd`: map bounds, spawn/supply access and geometry utilities; courtyard geometry is stored in its editable scene. `impact_effect.gd`: temporary splashes with shared geometry/materials.
- `character_animations.gd`: immutable gameplay animation library shared by actors. `projectile_visual.gd`: shared geometry with separate per-instance appearance.
- HUD health/ammo/results update from signals; camera projection and the contextual charge ribbon remain frame-based. Steady values do not trigger repeated ribbon/heart redraws.

AI targeted throws store the selected target and flight duration, then calculate velocity from the actual hand position at release, using projectile gravity. `tests/throw_release.gd` verifies the endpoint after a changed origin, wind-up timing, blocked release and ammunition; it also checks that the animation library is shared. Shape dimensions only change when posture changes and the standing clearance shape/hand bone index are reused.

Gameplay is assembled in code; the current map geometry is stored in an editable scene. The arena exposes small world services for existing tests and keeps direct camera/context references; no generic event bus or component framework is introduced.


## Courtyard blockout
The current level is `scenes/courtyard_blockout.tscn`, an editable, neutral 36 x 30 m layout. Its structure uses a roofless 12 x 10 m core, four 4 m-wide entrances, north/south flanks, 2.4 m-high spawn screens, and 1 m-high low covers. The core layout uses primitive geometry with matching box collisions; the composed level adds textured materials, modular buildings and background scenery. Opposite halves have equivalent rotated arrangements; overhead space stays open for ballistic throws.

Named StaticBody3D pieces hold both their mesh and collider so moving a piece in the editor moves its collision with it. `Starts` contains the six editable Marker3D starts; `SupplyStarts` contains North/South/Center ammo positions. Gameplay reads markers directly. `india_environment.gd` contains bounds and small environment utilities, not a second copy of the geometry. AI goals and supply planning use map bounds; actors are constrained by visible scenery collisions.

The match is a free-for-all for up to six participants, each with its own start marker. Respawn and improved navigation remain future work. Existing AI retains local obstacle steering. The previous decorated map remains available in Git history.

`tests/blockout.gd` checks six clear standing-capsule starts, four entrances, walking connectivity to supplies/opposing starts and a blocked spawn-to-spawn sightline. It also produces top-down and gameplay captures. Mechanics tests now use explicitly clear test lanes instead of relying on the previous map's obstacle positions.

## Dynamic supply placement
`ammo_director.gd` manages three supply instances across eight editable SupplyStarts markers. A collected instance waits for the existing 8-second cycle, then changes location only while inactive. The selected location appears as a transparent preview for the final 1.5 seconds. Available supplies never teleport. During the earlier cooldown the old ghost is hidden, so it does not falsely promise a refill at the old location.

Selection enforces at least 4 m from living players and 6 m from active/reserved supplies, and validates standing clearance against world collisions. A cached 1 m walkability grid estimates route distances around walls for every living participant. Inaccessible candidates are rejected; route-distance imbalance and use within the previous 20 seconds are penalized, then selection is randomized among the best three candidates. All candidates are outside starting areas. Activation rechecks clearance; an occupied preview is cancelled and replaced only at a valid position. If none is valid, retry after one second without reducing safety distances. Timers stop after the round. No extra resources, HUD panels, audio or power-ups are introduced.

`tests/dynamic_ammo.gd` checks candidate count, safe spacing/previews, activation exclusion, stable active pickups and refusal when every candidate is blocked. `tests/ammunition.gd` isolates fixed pickup lifecycle to test collection/consumption independently of the director. Supply fairness compares the longest and the shortest walk among the living participants; mechanics tests run as a duel with `participant_count = 2`.

## Free-for-all rules
Set `participant_count` on IndiaArena to 1-6; the default is 6: the local player and five bots, each on its own. `actors` is the roster and `living_actors()` lists who still competes, without vacant online seats. `is_player` only identifies local input/HUD ownership. `opponent` remains an alias to the first rival for duel tests, never the source of rules.

Each heart taken from an opponent is worth 1 point, eliminating adds 1 and being the last one standing adds 2. Damage belongs to the thrower, including projectiles still in the air after the thrower is eliminated; self damage never scores. The round ends when one or no participant remains, or when the time runs out, without the last-standing points if several are alive. Ties go to whoever survived longer. `match_report()` gives the result to `championship.gd`, and the local player wins with the first place and at least one point. There is no permanent score on the HUD.

AI prefers near opponents in sight, keeps its target with modest persistence and avoids those already chosen by other bots, so they do not gang up on anyone. Defeated actors stop acting/collecting, lose body collision and keep their death animation on the ground. When the local player is eliminated the others play on: the camera moves to the nearest living opponent, the mouse still turns it and the local hearts and ammunition are hidden.

Supply safety checks every living participant, and the walking distances from the eight fixed supply places are measured once per match. `tests/teams.gd` verifies the roster, targets, scoring with real projectiles, elimination, spectating, last-standing points, the time limit, ties, vacant seats and online replicas.

## Modular coordinated facial drawings
All actors keep the same base mesh, skeleton and UV layout. The exported actor `appearance` field accepts a `character_appearance.gd` Resource; assign it before adding an actor to the scene. The current preset is `assets/characters/appearances/indian_male.tres`. It defines original skin, prepared clean facial source, normalized UV region, atlas columns and semantic frame indices. Create another preset for a new skin instead of editing character/controller code. Resources are treated as immutable; shader state remains per actor.

`coordinated-expressions.svg` contains complete coordinated neutral, blink, impact and focused drawings, including eyes, brows, mouth and the current moustache style. The current atlas has one row and four padded frames. Other identities can reuse it or supply a style-specific atlas without changing the controller. The original Kenney skin stays untouched. The cleaned source is an AI-assisted edit of that skin; its import is limited to 512 px because it supplies only skin color/texture. The shader samples it only inside the configured face UVs, feathering the boundary; everything outside uses the original skin. There is no runtime neighbor-pixel cleanup. Mouth opening is a drawing, not 3D deformation.

The presentation component listens for hit/focus events. Charging/wind-up selects focused; blink temporarily overrides it for 0.12 s and restores the prior focus state; impact has priority for 0.35 s; defeated actors keep impact and stop blinking. Existing gameplay signals/state and team rules are preserved. No per-frame facial processing, extra face meshes, decal or transparent body pass are used. Textures, atlas, shader and geometry are shared; ShaderMaterial uniforms are independent per character. Additional skin presets require a compatible clean source and the same UV convention; no support for arbitrary unrelated character topology is implied.

Run `tests/faces.gd` with a window for neutral/blink, impact/neutral and focused/neutral captures, independent state/shared-asset assertions, focus restoration after blinking, impact priority and defeat handling. Gameplay regressions are covered by the existing smoke/team/movement/UI suites.

## Reliable test execution

Use the bounded runner described in [docs/TESTING.md](docs/TESTING.md). Edit arena geometry and markers in scenes/environment/courtyard_structure.tscn; the composed level inherits this structure. The art builder reads only that source and generates stable resource IDs.
