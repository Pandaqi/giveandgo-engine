# towerfall-like-games

The shared framework behind **Kickback!** and the next games in the series:
local-multiplayer, single-screen, ball-bouncing action games in the spirit of
Towerfall. It is engine code, data rules, UI kit, art and audio toolkits,
authoring pipeline, tests and role skills — everything a new game needs
before it adds its own modes, arenas and art.

Built for **Godot 4.8** (GL Compatibility renderer, GDScript, 1280 × 720,
120 physics ticks per second, physics interpolation on).

## What is in the kit

| Layer / folder | What it gives a game |
| --- | --- |
| `core/` | Services with no game-module references: math (`AimMath`, `AimAssist`, `BallPhysics`, `KickMath`, `SegmentMath`, `WrapMath`, `FlowMeter`, `ScoreRules`), input (`InputHub`, `InputCatalog`, `PlayerIntent`, `DeviceReader`, `MenuKeys`), tuning (`TuningProfile` + `PlayerTune`, `BallTune`, `EnemyTune`, `TargetTune`, `RoundTune`, `FeedbackTune`, `UiTune`, presets, live panel), fx (`CameraRig`, `Fx`, `HitStop`, `PendingCall`, `WrapSnap`), audio (`AudioDirector`, `Sfx` + 27 clips), UI (`UiKit`, `UiTheme`, `PopStyle`, `PauseMenu`, `SettingsPanel`, `ResultsPanel`, `JoinCards`, `KeyHint`, fonts, art), debug, settings and the `TestKit` test helpers. |
| `modules/arenas/` | Tile arena model, grid, wrap-aware `TileMover`, timed spikes, `ArenaSpec`, `ArenaView` (baking, lighting, themes), `ArenaRules` (edge gaps, mirror, open ratio, clearance, placement), `ArenaOpenness` (void size, sight lines), `ArenaScale` (growth for 3+ players), `EnemyStuckProbe`. |
| `modules/balls/` | `Ball`, `BallSpec`, `BallFlight` (pass growth, shrink, throw-curve assist, corner slide), `BallVisuals`, pluggable `BallBehavior` registry with `standard` and `boomerang` flight rules, and three reference ball types. |
| `modules/goals/` | Bonus gates (`Goal`, `GoalSpec`, placements): Speed, Shield and Extra Ball boons. |
| `modules/players/` | `Player` + `PlayerBallPlay` (360° aim, hold/toss/throw, multi-ball hold, swept dash-catch, body kicks), `PlayerAimIndicator`, `PlayerVisuals`, `PlayerRespawn`, `PlayerAnim`, `PlayerPortrait`. |
| `modules/enemies/` | `Enemy` + `EnemySpec` + `EnemyBehaviors` registry, `EnemyShot`, reference monsters (Slime, Bat, Shellback, Spitter, Bramble Grub, Digger Mole, Storm Crow, Hush Wisp, Puff Pod) and the exhaustive `EnemyStuckProbe`. |
| `modules/stage/` | `GameStage` (the shared world every mode instantiates), `StageContacts` (ball/enemy/goal/shot contacts, stomps, boons, spawning), `FeedbackDirector`, `GameChrome` (pause, settings, tuning panel, debug), `StageLayout`, `StageLoadout`, `StageDebug`, `SpawnPortal`, `Scoreboard`. |
| `modules/lobby/` | The one `MainMenu`, the one shared `LoginScreen` / `PlayerLogin` (join, pick fighter + colour, ready), `LobbySession` hand-off, `PlayerPicks`, and the complete local Versus mode (`VersusDirector`, `VersusRules`, `VersusHud`, Duel Court arena) as the worked mode template. |
| `tools/` | Authoring (`author-io`, `author-input`, `author-tuning`, `author-specs` for the reference cast, `map-builder`, `arena-gates`), art toolkit (`raster.py`, `uikit.py`, `audio.py`, `sprites.py`, `player_sprites.py`, `arenas.py`), gates and checks (`run-tests.gd`, `check-warnings.py`, `compile-all.gd`, `arena-draft.gd`, `arena-report.gd`, `lint-structure.py`). |
| `skills/` | Role skills (game designer, level designer, gameplay developer, art designer, sound designer, QA engineer, reviewer) and the pipeline that drives a change through them. |
| `docs/` | `architecture.md`, `series-kit.md`, `workflow.md`, `new-game.md`, and this repo's `template/project.godot`. |

The framework ships the reference cast as data too (ball specs, monster
specs, goal specs, tuning profile, input catalog, fonts, UI art, sound clips,
Duel Court arena). A new game reuses or replaces them.

## What a game adds on top

- **Mode modules** under `modules/<mode>/` (a director, HUD, rules, scene and
  tests). Modes are siblings: they share `core/` and lower modules, never
  each other's classes. The reference game adds `campaign`, `arcade` and `lab`;
  `modules/lobby/versus/` shows the smallest complete mode.
- **Menu wiring**: entries in `MainMenu.ENTRIES` / `MODE_BY_ID` and
  `LoginScreen.MODES` (plus the guarded navigation allow-list in
  `tools/framework.json`).
- **Content data**: tuning values, arenas and spawns, waves and levels, theme
  art. In Kickback! that lives in `tools/authoring/{arena-campaign,
  author-campaign, author-arenas, author-entry, author-resources}.gd`,
  `tools/generate-assets.py`, `tools/art/{mossy,themes_extra,sky_theme,
  worldmap}.py`, and the generated `.tres`/`.png` files under `modules/`.
- **Lint config**: `tools/framework.json` declaring every new mode module and
  its allowed navigation paths (see `tools/lint-structure.py`).
- **Game docs and tests**: README, campaign plan, mode plans, extra tests.

## Start a new game

Full checklist: [`docs/new-game.md`](docs/new-game.md). Short version:

```bash
git clone https://github.com/Pandaqi/towerfall-like-games.git my-game/towerfall-like-games
cd my-game
python towerfall-like-games/sync_framework.py pull . --project
./engines/godot-v4.8.exe --headless --path . --import
```

`pull` copies the shared folders, the lint and the docs into the new project;
`--project` drops `template/project.godot` in place when the project has none.
Then create a mode module, register it in `tools/framework.json`, add it to
the menu and login screen, and author its data.

## Syncing with the games that use it

Games keep the framework checked out as `towerfall-like-games/` (a nested git
repository). The shared file list lives in `framework-files.json`.

```bash
# In a game project (Kickback! ships tools/sync-framework.py as a wrapper):
python tools/sync-framework.py status    # list differences; exit 1 when out of sync
python tools/sync-framework.py push      # game shared files -> framework (mirror)
python tools/sync-framework.py pull [target_dir] [--force] [--project]

# Or directly in the framework repo:
python towerfall-like-games/sync_framework.py push --game ..
python towerfall-like-games/sync_framework.py pull ../new-game --project
```

- **push** copies changed/new shared files from the game into the framework
  and removes shared files the game deleted. Files listed under
  `framework_only` (this README, the sync tool, the manifest, the templates,
  `docs/new-game.md`, `tools/lint-structure.py`, `tools/dev/arena-report.gd`)
  are never overwritten by push.
- **pull** copies the shared files plus `tools/lint-structure.py` and
  `docs/new-game.md` (and `project.godot` with `--project`) into a game
  project. Existing files are skipped unless `--force` is given. `.import`
  files are never synced: Godot regenerates them in each game.
- **status** compares both sides file by file.

Typical loop when the framework improves: edit it in the game, run `push`,
review `git -C towerfall-like-games diff`, commit and push the framework repo,
then `pull --force` in the other games (or `git -C <game>/towerfall-like-games pull`).

## Checks

The framework checkout has no `project.godot` (it is not a runnable game), so
the Godot test runner is meant to run inside a game project. From the
framework folder itself you can always run the structure gate:

```bash
cd towerfall-like-games
python tools/lint-structure.py
```

Inside a game that contains the framework, run the usual commands from the
game root: `--import`, authoring, `python tools/lint-structure.py`,
`tools/run-tests.gd`, `tools/check-warnings.py` (see `docs/workflow.md`).

## Credits

Pixel fonts bundled in `core/ui/fonts/` (Pixeloid, PixeloidSans,
PixeloidSansBold, PixeloidMono, PixelAzureBonds) are free for commercial use:
<https://www.fontspace.com/collection/pixel-fonts-free-commercial-use-cxp682l>
