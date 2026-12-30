# Give & Go framework (`giveandgo-engine`)

The shared engine behind **Kickback!** and every other **Give & Go** game.
Give & Go is the franchise of local-multiplayer couch co-op games about
skill, expression, teamwork, fast reactions, throwing things and platforming:
give (throw, pass, serve) and go (move, dodge, catch the return). It is engine
code, data rules, UI kit, art and audio toolkits, authoring pipeline, tests and
role skills — everything a new game needs before it adds its own modes, arenas
and art. Kickback! is the first Give & Go game; **Foodball** (cozy kitchen
co-op, in the sibling project `foodball/`) is the second; Comeback! (boomerang
combat) is the next prototype. None of them need kicking.

Built for **Godot 4.8** (GL Compatibility renderer, GDScript, 1280 × 720,
120 physics ticks per second, physics interpolation on).

## What is in the kit

| Layer / folder | What it gives a game |
| --- | --- |
| `core/` | Services with no game-module references: math (`AimMath`, `AimAssist`, `BallPhysics`, `KickMath`, `SegmentMath`, `WrapMath`, `FlowMeter`, `ScoreRules`), input (`InputHub`, `InputCatalog`, `PlayerIntent`, `DeviceReader`, `MenuKeys`), tuning (`TuningProfile` + `PlayerTune`, `BallTune`, `EnemyTune`, `TargetTune`, `RoundTune`, `FeedbackTune`, `UiTune`, presets, live panel), fx (`CameraRig`, `Fx`, `HitStop`, `PendingCall`, `WrapSnap`, `Replay` tapes + `ReplayExport` GIF/WebM), audio (`AudioDirector`, `Sfx` + 27 clips), UI (`UiKit`, `UiTheme`, `PopStyle`, `PauseMenu`, `SettingsPanel`, `ResultsPanel`, `JoinCards`, `KeyHint`, fonts, art), debug, settings (`GameSettings`: screen shake, flash strength, colour-blind team patterns, large text, toggle aim, swapped pad buttons) and the `TestKit` test helpers. |
| `modules/lobby/` | The one `MainMenu`, the one shared `LoginScreen` / `PlayerLogin` (join, pick crew avatar + colour, ready), `LobbySession` hand-off, `PlayerPicks`, the mode catalog (`session/`: `ModeCatalog`, `ModeDef`, plus `TeamshotWeekly` seeded weekly cards and `TeamshotLeaderboard`), the complete local Versus mode (`VersusDirector`, `VersusRules`, `VersusHud`, Duel Court arena) as the worked mode template, and the shared **Teamshot** co-op score-attack mode (`teamshot/`: `TeamshotDirector`, `TeamshotRules`, `TeamshotHud`, `TeamshotRuleset`, `TeamshotTune`; each game authors a ruleset resource, including seeded weekly rows). |
| `modules/arenas/` | Tile arena model, grid, wrap-aware `TileMover`, timed spikes, `ArenaSpec` (incl. named `markers`), `ArenaView` (baking, lighting, themes), `ArenaRules` (edge gaps, mirror, open ratio, clearance, placement), `ArenaOpenness` (void size, sight lines), `ArenaScale` (growth for 3+ players; moves markers), `EnemyStuckProbe`. |
| `modules/balls/` | `Ball`, `BallSpec`, `BallFlight` (pass growth, shrink, throw-curve assist, corner slide), `BallVisuals`, pluggable `BallBehavior` registry with `standard` and `boomerang` flight rules, and three reference ball types. |
| `modules/goals/` | Bonus gates (`Goal`, `GoalSpec`, placements): Speed, Shield and Extra Ball boons. |
| `modules/players/` | `Player` + `PlayerBallPlay` (360° aim, hold/toss/throw, multi-ball hold, swept dash-catch, body kicks), `PlayerAimIndicator`, `PlayerVisuals` (costume sheet override, colour-blind pattern), `PlayerRespawn`, `PlayerAnim`, `PlayerPortrait`, and the shared 12-avatar **Go Crew** sheet (18 frames of 44 px per avatar incl. WIN, LOSE and WAVE, team-colour shader, portraits tinted with the same rule). |
| `modules/enemies/` | `Enemy` + `EnemySpec` + `EnemyBehaviors` registry, `EnemyShot`, reference monsters (Slime, Bat, Shellback, Spitter, Bramble Grub, Digger Mole, Storm Crow, Hush Wisp, Puff Pod) and the exhaustive `EnemyStuckProbe`. |
| `modules/stage/` | `GameStage` (the shared world every mode instantiates; `add_zone`, `spawn_item`, `set_crew_costume`), `StageContacts` (ball/enemy/goal/shot contacts, stomps, boons, spawning), `FeedbackDirector`, `GameChrome` (pause, settings, tuning panel, debug, `apply_match_rules`), `StageLayout`, `StageLoadout`, and `extras/` (`ThreatSweep`, `LivesLedger`, `Scoreboard`, `SpawnPortal`, `StageDebug`). |
| `tools/` | Authoring helpers (`author-io`, `map-builder`, `arena-gates`, steps under `authoring/steps/`), the full asset generator (`generate-assets.py`) and art toolkit (`raster.py`, `uikit.py`, `audio.py`, `sprites.py`, the Go Crew package `crew/`, `arenas.py`, theme painters under `themes/` for the classic themes plus the bistro kitchens and Sun Temple, and the tiled world-map package `worldmap/`), the shared dev pipeline in `dev/` (`capture.sh` + `capture.gd` for stills, clips, replay tapes and GIF/WebM, `bot-pilot.gd` + `bot-nav.gd` demo bot, `marketing.py` + `marketing-plan.json` for the one-command media kit incl. `--hires`, `--only variants` and `--pack`, `steam-art.gd` for the Go Crew hero key art, Steam capsules, library art and client icon, `arena-draft.gd`, `arena-report.gd`, `compile-all.gd`), gates and checks (`run-tests.gd`, `check-warnings.py`, `lint-structure.py`). |
| `skills/` | Role skills (game designer, level designer, gameplay developer, art designer, sound designer, QA engineer, reviewer) and the pipeline that drives a change through them. |
| `docs/` | `franchise-plan.md` (the Give & Go constitution), `marketing.md` (media kit pipeline), `architecture.md`, `series-kit.md`, `workflow.md`, `new-game.md`, the runnable `template/` project, and `tools/lint-structure.py`. |

The framework ships the reference cast as data too (ball specs, monster
specs, goal specs, tuning profile, input catalog, fonts, UI art, sound clips,
Duel Court arena). A new game reuses or replaces them.

## What a game adds on top

- **Mode modules** under `modules/<mode>/` (a director, HUD, rules, scene and
  tests). Modes are siblings: they share `core/` and lower modules, never
  each other's classes. Kickback! adds `campaign`, `arcade` and `lab`;
  Foodball adds `modules/foodball/{game,ui,authoring,data,tests,art}`;
  `modules/lobby/versus/` and `template/modules/mygame/` show the smallest
  complete modes.
- **Mode catalog**: a `ModeCatalog` resource with `ModeDef` rows (game mode,
  Teamshot row with `ruleset_path`, optional weekly row) and the `[giveandgo]
  mode_catalog` project setting. `MainMenu` and `LoginScreen` read it, so no
  menu or login tables need edits.
- **Content data**: tuning values, arenas and spawns, waves and levels, theme
  art. In Kickback! that lives in `tools/authoring/{arena-campaign,
  author-campaign, author-arenas, author-entry}.gd`, `tools/author-resources.gd`,
  and the generated `.tres`/`.png` files under `modules/`. The reference game
  ships 10 classic arena themes and a tiled, layered campaign world map
  (`tools/art/worldmap/` + editable layout JSON); the framework adds three
  bistro kitchens and the Sun Temple.
- **Lint config**: `tools/framework.json` or `tools/authoring/framework.json`
  declaring every new mode module and its allowed modules and navigation paths
  (see `tools/lint-structure.py`).
- **Game docs and tests**: README, campaign plan, mode plans, replay, weekly,
  accessibility and contract tests.

## Marketing kit

One command records stills, gameplay clips, a showcase montage (16:9 plus
blurred-background vertical 1080 × 1920 and square 1080 × 1080 cuts), a
captioned README, the Go Crew hero key art with every Steam capsule size and
the Steam store text from the game's `tools/dev/marketing-plan.json`:

```bash
python tools/dev/marketing.py                  # full kit
python tools/dev/marketing.py --list           # planned shots
python tools/dev/marketing.py --only ui        # one group or shot ids
python tools/dev/marketing.py --only capsules  # Steam art + store text
python tools/dev/marketing.py --only store     # store text only
```

It runs on the shared `tools/dev/capture.sh`/`capture.gd` drivers and demo
bot; details in [`docs/marketing.md`](docs/marketing.md).

## Start a new game

Full checklist: [`docs/new-game.md`](docs/new-game.md). Read
[`docs/franchise-plan.md`](docs/franchise-plan.md) first for the franchise
rules every game follows. Short version:

```bash
# Workspace layout: giveandgo-engine/ next to your game folder.
git clone https://github.com/Pandaqi/giveandgo-engine.git giveandgo-engine
mkdir my-game && cd my-game
python ../giveandgo-engine/sync_framework.py pull . --project
cp -r ../giveandgo-engine/template/modules/mygame modules/
./engines/godot-v4.8.exe --headless --path . --import
```

`pull` copies the shared folders plus `tools/lint-structure.py`,
`docs/new-game.md`, `.gitignore`, `tools/sync-framework.py` and
`tools/author-resources.gd` into the new project; `--project` drops
`template/project.godot` in place when the project has none. Then copy the
template module, author the mode catalog and its data, and run the contract
tests (details in `docs/new-game.md`).

## Syncing with the games that use it

Games hold a synced **copy** of the shared files at their own root; the
framework repo itself sits next to the game folders (`giveandgo-engine/`,
`kickback/`, `foodball/`). The shared file list lives in
`framework-files.json`.

```bash
# In a game folder (Kickback! and Foodball ship tools/sync-framework.py as a
# wrapper; it finds the framework through GIVEANDGO_ENGINE or ../giveandgo-engine):
python tools/sync-framework.py status       # list differences; exit 1 when out of sync
python tools/sync-framework.py push         # game shared files -> framework (mirror)
python tools/sync-framework.py pull --force # framework -> this game

# Or from the workspace root:
python giveandgo-engine/sync_framework.py pull foodball --force
```

- **push** copies changed/new shared files from the game into the framework
  and removes shared files the game deleted. Files listed under
  `framework_only` (this README, the sync tool, the manifest, `template/`,
  `docs/new-game.md`, `docs/marketing.md`, `tools/lint-structure.py`) are
  never overwritten by push. `tools/dev/marketing-plan.json` is one shared
  slot: it mirrors the plan of the game that pushed last, so keep Kickback!'s
  plan in sync and push from the reference game.
- **pull** copies the shared files plus `tools/lint-structure.py`,
  `docs/new-game.md`, `.gitignore`, `tools/sync-framework.py` and
  `tools/author-resources.gd` (and `project.godot` with `--project`) into a
  game project. Existing files are skipped unless `--force` is given.
  `.import` files are never synced: Godot regenerates them in each game.
- **status** compares both sides file by file.

**Rule for every agent:** start work in a game by updating the framework
repo (`git -C ../giveandgo-engine pull --ff-only`) and running
`python tools/sync-framework.py status`; pull shared files into the game when
the framework is ahead. End work by running `push`, confirming `status` is in
sync, and committing and pushing `../giveandgo-engine`.

Typical loop when the framework improves: edit it in Kickback!, run `push`,
review `git -C ../giveandgo-engine diff`, commit and push the framework repo,
then pull into the other games (`python tools/sync-framework.py pull --force`
in `foodball/`).

## Checks

The framework checkout has no `project.godot` (it is not a runnable game), so
the Godot test runner is meant to run inside a game project. From the
framework folder itself you can always run the structure gate:

```bash
cd giveandgo-engine
python tools/lint-structure.py
```

Inside a game that contains the framework, run the usual commands from the
game root: `--import`, authoring, `python tools/lint-structure.py`,
`tools/run-tests.gd`, `tools/check-warnings.py` (see `docs/workflow.md`).

## Credits

Pixel fonts bundled in `core/ui/fonts/` (Pixeloid, PixeloidSans,
PixeloidSansBold, PixeloidMono, PixelAzureBonds) are free for commercial use:
<https://www.fontspace.com/collection/pixel-fonts-free-commercial-use-cxp682l>
