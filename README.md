# Give & Go engine (`giveandgo-engine`)

The shared engine behind **Kickback!**, **Foodball** and every other
**Give & Go** game: local-multiplayer couch co-op games about skill, teamwork,
fast reactions, throwing things and platforming — give (throw, pass, serve)
and go (move, dodge, catch the return). It holds everything current and future
games share, and nothing that only one game needs.

Built for **Godot 4.8** (GL Compatibility renderer, GDScript, 1280 × 720,
120 physics ticks per second, physics interpolation on).

## How games use it: git submodule

`giveandgo-engine` is a normal GitHub repo
([`Pandaqi/giveandgo-engine`](https://github.com/Pandaqi/giveandgo-engine)).
Every game repo **clones it into itself as a git submodule** at its root:

```
kickback/                    game repo
  giveandgo-engine/          git submodule = this repo (never edited as a copy)
    core/ modules/ tools/ docs/ skills/ template/
  modules/ tools/ data/ docs/ README.md
  .gitmodules                url = https://github.com/Pandaqi/giveandgo-engine.git
```

Game code uses shared files directly at `res://giveandgo-engine/...` (for
example `res://giveandgo-engine/modules/lobby/main-menu.tscn`). Game files
stay at `res://modules/...`, `res://tools/...`, `res://data/...`. There is no
copying, mirroring or syncing script.

- **New game:** `git submodule add https://github.com/Pandaqi/giveandgo-engine.git giveandgo-engine`
  in the new game repo, then follow `docs/new-game.md`.
- **Start of work:** `git submodule update --init --recursive` and
  `git -C giveandgo-engine pull --ff-only` so the game is on the latest engine.
- **Changing shared code:** edit inside `giveandgo-engine/`, commit and push
  the engine repo, then commit the updated submodule pointer
  (`git add giveandgo-engine`) in each game.

## What is in the engine

| Layer / folder | What it gives a game |
| --- | --- |
| `core/` | Services with no game-module references: math (`AimMath`, `AimAssist`, `BallPhysics`, `KickMath`, `SegmentMath`, `WrapMath`, `FlowMeter`, `ScoreRules`), input (`InputHub`, `InputCatalog`, `PlayerIntent`, `DeviceReader`, `MenuKeys`), tuning (`TuningProfile`, sections, presets, live panel), fx (`CameraRig`, `Fx`, `HitStop`, `PendingCall`, `WrapSnap`, `Replay` + `ReplayExport`, and the shared pixel outline: `outline.gdshader` + `PixelOutline`), audio (`AudioDirector`, `Sfx` + 27 clips), UI (`UiKit`, `UiTheme`, `PopStyle`, `PauseMenu`, `SettingsPanel`, `ResultsPanel`, `JoinCards`, `KeyHint`, fonts, art), debug, settings and `TestKit`. |
| `modules/lobby/` | The one `MainMenu`, the one shared `LoginScreen` / `PlayerLogin`, `LobbySession`, `PlayerPicks`, the mode catalog (`ModeCatalog`, `ModeDef`, weekly and leaderboard helpers), the complete local **Versus** mode (Duel Court) and the shared **Teamshot** co-op score-attack mode (each game authors a `TeamshotRuleset`). |
| `modules/arenas/` | Tile arena model, grid, wrap-aware `TileMover`, timed spikes, `ArenaSpec` (incl. named `markers`), `ArenaView`, `ArenaRules`, `ArenaOpenness`, `ArenaScale`, `EnemyStuckProbe`, and the reference theme `themes/reference/duel-court`. |
| `modules/balls/` | `Ball`, `BallSpec`, `BallFlight`, `BallVisuals`, the `BallBehavior` registry (`standard`, `boomerang`), reference ball specs. |
| `modules/goals/` | Bonus gates (`Goal`, `GoalSpec`): Speed, Shield and Extra Ball boons. |
| `modules/players/` | `Player` + `PlayerBallPlay` (360° aim, hold/toss/throw, multi-ball hold, swept dash-catch, body kicks), `PlayerAimIndicator`, `PlayerVisuals` (outline + halo, colour-blind pattern), `PlayerRespawn`, `PlayerAnim`, `PlayerPortrait`, and the shared 12-avatar **Go Crew** sheet. |
| `modules/enemies/` | `Enemy` + `EnemySpec` + `EnemyBehaviors`, `EnemyShot`, reference monsters and `EnemyStuckProbe`. |
| `modules/stage/` | `GameStage` (`add_zone`, `spawn_item`, `set_crew_costume`), `StageContacts`, `FeedbackDirector`, `GameChrome`, `StageLayout`, `StageLoadout`, `extras/`. |
| `tools/` | Authoring helpers (`author-io`, `map-builder`, `arena-gates`, `author-themes`, `author-specs`, `author-tuning`, `author-input`, `author-arenas` for Duel Court, `author-entry`), `author-resources.gd`, the generator and art toolkit (`raster.py`, `uikit.py`, `audio.py`, `sprites.py`, `crew/`, the generic theme builder `arenas.py` + `theme_kit.py`), the dev pipeline (`capture.sh`/`capture.gd`, `bot-pilot.gd`, `bot-nav.gd`, `marketing.py`, `steam-art.gd`, arena draft/report, `compile-all.gd`), and the gates (`run-tests.gd`, `check-warnings.py`, `lint-structure.py`). |
| `skills/` | Role skills and the pipeline that drives a change through them. |
| `docs/` | `franchise-plan.md`, `architecture.md` (shared engine only), `workflow.md`, `new-game.md`, `series-kit.md`, `marketing.md`, `mode-boomerang.md`. Game architecture lives with the games (`kickback/docs/architecture.md`, `foodball/docs/foodball.md`). |
| `template/` | Runnable skeleton for a new game repo. |

**Reference data** ships with the engine: input catalog, reference tuning
profile + presets, reference cast specs (balls, monsters, goals), Duel Court
arena and its reference theme. A game reuses or replaces it.

## Pixel-perfect outlines

`core/fx/outline.gdshader` + `PixelOutline` (`core/fx/pixel-outline.gd`) draw
a hard-edged ring of whole texels around any sprite silhouette (with an
optional halo and hit flash), so nearest-scaled pixel art stays crisp. Use
`PixelOutline.material(2)` or `PixelOutline.apply(sprite, 2)`; materials are
cached and shared. Players, monsters, balls (incl. Foodball dishes), kitchen
stations, customers and order icons use it.

## What a game owns

- **Mode modules** under `modules/<mode>/` (director, HUD, rules, scene,
  tests): Kickback! has `campaign`, `arcade`, `lab`; Foodball has `foodball`.
- **Its own data and art:** mode catalog, Teamshot ruleset, tuning profile,
  arenas, themes (with its own `tools/generate-assets.py` + theme painters),
  docs and `tools/dev/marketing-plan.json`.
- **Its own authoring entry:** `tools/authoring/author-entry.gd` or
  `modules/<game>/authoring/author-entry.gd`, run through the engine's
  `tools/author-resources.gd`.
- **Lint config:** `tools/authoring/framework.json` (or `tools/framework.json`)
  with its modules and navigation paths.

## Working in a game repo

Run from the game project root (`giveandgo-engine/` is the submodule):

```bash
python giveandgo-engine/tools/generate-assets.py        # engine-owned art + audio (writes inside the submodule)
python tools/generate-assets.py                         # the game's own art
../engines/godot-v4.8.exe --headless --path . --import
../engines/godot-v4.8.exe --headless --path . --script res://giveandgo-engine/tools/author-resources.gd
#   add `-- --engine` to re-author the engine's reference data (maintainers)
python giveandgo-engine/tools/lint-structure.py
python giveandgo-engine/tools/check-warnings.py
../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://giveandgo-engine/tools/run-tests.gd
python giveandgo-engine/tools/dev/marketing.py          # media kit from the game plan
```

Hard rules: no code file over 500 lines, no folder over 10 countable entries
(`*.import` and `*.uid` sidecars do not count), feature-first modules, and the
module dependency allow-list checked by `lint-structure.py`.
