# Starting a new Give & Go game on the framework

This checklist takes an empty folder to a playable first mode plus Teamshot
by data on `giveandgo-engine`. Read [`series-kit.md`](series-kit.md) for the
audit of what to reuse, [`architecture.md`](architecture.md) for how the
pieces fit and [`franchise-plan.md`](franchise-plan.md) for the rules every
game obeys.

## 0. Repository layout and sync

```
workspace/
  giveandgo-engine/   the framework repo (single source of truth for shared files)
  kickback/           reference game (synced COPY of the framework + its own mode)
  foodball/           second game (same model)
```

No game contains a nested clone of the framework: each game holds a synced
copy of the shared files at its own root. `framework-files.json` lists what
is shared (`shared`), what lives only in the framework (`framework_only`) and
what a pull copies into a new game (`pull_extras`).

**Before any work session:** update the framework checkout
(`git -C ../giveandgo-engine pull --ff-only`), check the game with
`python tools/sync-framework.py status`, and pull when the framework is ahead:
`python tools/sync-framework.py pull --force` (from the game folder; it finds
the sibling `../giveandgo-engine`). **Never edit a shared file in a game
without pushing it back:**

```bash
python tools/sync-framework.py push     # mirror game -> ../giveandgo-engine
python tools/sync-framework.py status   # must report: in sync
git -C ../giveandgo-engine add -A
git -C ../giveandgo-engine commit -m "Describe the shared improvement"
git -C ../giveandgo-engine push
```

Games update with `git -C ../giveandgo-engine pull` and
`python ../giveandgo-engine/sync_framework.py pull <game> --force`.

## 1. Create the project and copy the template skeleton

```bash
mkdir mygame && cd mygame
python ../giveandgo-engine/sync_framework.py pull . --project
cp -r ../giveandgo-engine/template/modules/mygame modules/
cp ../giveandgo-engine/template/docs/marketing-plan.md docs/marketing-plan.md
cp ../giveandgo-engine/template/tools/framework.json tools/framework.json
mkdir -p tools/dev && cp ../giveandgo-engine/template/tools/dev/marketing-plan.json tools/dev/
mkdir -p engines && cp <godot 4.8> engines/
./engines/godot-v4.8.exe --headless --path . --import
./engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd
```

- `pull . --project` copies `core/`, the shared `modules/` (`arenas` with all
  themes, `balls`, `goals`, `players`, `enemies`, `stage`, `lobby` including
  the shared modes Teamshot, Versus, Teamshot of the Week and Comeback!),
  `skills/`, shared `tools/` (art toolkit, authoring helpers, test runner,
  capture, marketing pipeline), shared docs, plus `tools/lint-structure.py`,
  `tools/sync-framework.py`, `tools/author-resources.gd`, this page and
  `.gitignore`. `--project` copies `template/project.godot` when the project
  has none.
- `template/project.godot` keeps the required sections: `viewport 1280×720`,
  `stretch/mode="canvas_items"`, `physics_ticks_per_second=120`,
  `physics_interpolation=true`, the GDScript warning flags and
  `[giveandgo] default_profile` + `mode_catalog`. Set `config/name` and
  `config/description`.
- `template/modules/mygame/` is a thin, working game module:
  - `mygame.tscn` + `mygame-director.gd` — a playable 60 second mode on the
    shared `GameStage`, `GameChrome`, shared login hand-off (`LobbySession`),
    `PlayerPicks` and `ResultsPanel`. Replace the kick-the-ball loop with your
    rules; keep the plumbing.
  - `authoring/author-entry.gd` — authors the game arena (with the shared
    `MapBuilder` and `ArenaGates`), the `TeamshotRuleset` stub, the default
    `TuningProfile` and the `ModeCatalog`. `tools/author-resources.gd` finds
    `res://modules/<game>/authoring/author-entry.gd` automatically.
  - `tests/test_contract.gd` — contract tests for the new project (see §5).
- Rename `mygame` / "Mygame" to your game id and title in `project.godot`,
  `tools/framework.json`, the module folder and files, `class_name` and the
  `res://modules/mygame/...` paths of the authoring script and director.

## 2. Modes are data: the mode catalog

`MainMenu` and `LoginScreen` read the game's **ModeCatalog** (project setting
`giveandgo/mode_catalog`, default the shared Kickback! catalog). No menu code
or login-table edits are needed for a new mode. Each `ModeDef` entry holds:

| Field | Meaning |
| --- | --- |
| `id` | mode id stored in `LobbySession.chosen_mode()` |
| `title`, `menu_label`, `note` | main menu button text and the bottom note |
| `subtitle`, `ready_text` | login screen subtitle and ready line |
| `scene` | scene opened after the shared login screen |
| `min_players` | players needed before the login screen starts |
| `ruleset_path` | Teamshot ruleset for entries that use the shared Teamshot scene (empty = the game's default ruleset) |
| `weekly` | true for the seeded "Teamshot of the week" entry |
| `order` | main menu sort order |

The catalog also carries `game_title`, `game_subtitle` and `sticker_text` for
the main menu. The template catalog ships two rows: the game mode and
`mygame-teamshot` — the shared Teamshot scene with the game's ruleset. That is
the whole Teamshot integration: author a `TeamshotRuleset` (id, title,
subtitle, arena/ball/enemy spec paths, optional `chain_rule = &"boomerang"`),
list the entry, done. Add a second Teamshot row with `weekly = true` for a
seeded "Teamshot of the Week" (fixed ISO-week seed, ruleset hash and local
leaderboard are shared) or `ruleset_path` pointing at another ruleset (see
the Comeback! entry in the reference game).

The Physics Lab row only appears when the game has `modules/lab/lab.tscn`;
Settings and Quit always follow the catalog modes.

## 3. Create your own mode module

A mode is a folder under `modules/<mode>/` with a director script, a `.tscn`
root that runs it, a HUD and tests. `modules/mygame/` in the template and
`modules/lobby/versus/` in the framework are the smallest complete examples.

The director pattern:

1. Load `profile` (`TuningStore.load_default()`, which honours the
   `giveandgo/default_profile` project setting) and `catalog`
   (`InputCatalog.load_default()`), honouring optional test overrides.
2. Create `GameStage`, add it, call `stage.setup(profile, catalog)`, then
   `stage.set_arena(your_arena)` (from your authored `ArenaSpec`).
3. Add `GameChrome`, call `chrome.setup(profile, catalog, "<side link
   label>")` and connect pause / restart / title / quit / settings /
   profile-replaced / leave signals.
4. Restore the seats chosen on the shared login screen:
   `LobbySession.apply_to(stage.input_hub, picks)` and apply each player's
   skin (`PlayerPicks` + `Player.apply_skin`, optional third argument: costume
   sheet override; `stage.set_crew_costume()` applies one to the whole crew).
5. Add a `CanvasLayer` with your HUD and a `ResultsPanel`; call
   `chrome.apply_match_rules(stage, playing, aim_assist)` every time state,
   settings or mode change (it applies the accessibility settings: shake,
   flash, colour-blind team patterns, toggle aim, swapped pad buttons, and
   locks seats).
6. Tick in `_physics_process`, poll menu input with `MenuKeys`, and finish
   with `ResultsPanel.open(..., actions, columns)`.

Rules of the house (enforced by `tools/lint-structure.py`):

- Declare the module in `tools/framework.json`:
  `{"modules": {"mygame": ["stage", "arenas", "players", "balls", "enemies", "lobby"]}, "nav_paths": {"mygame": ["lobby"], "lobby": ["mygame"]}}`.
  A module may use `core/` and only the modules listed for it; modes never
  use each other's classes. Navigation between modes goes through guarded
  scene paths (`ResourceLoader.exists`) only. Test files under `tests/` are
  exempt (they may test across modules).
- Files stay under 500 lines; folders hold at most 10 entries (sidecars do
  not count).
- Numbers live in tuning sections (`Resource` with `@export`s) or spec
  resources, never hard-coded in rule code. A mode adds its own numbers by
  appending a section resource to `TuningProfile.extra_sections`; the tuning
  panel and presets pick it up automatically.
- Reusable stage hooks: `stage.add_zone(id, position, radius)` +
  `zone_reached` for delivery zones, `stage.spawn_item(spec, at, velocity)`,
  `stage.set_crew_costume()` and the accessibility setters; `ArenaSpec.markers`
  carries named point groups through arena scaling.
- Screens use `UiKit` styles and the `PopStyle` motif (pop burst, checker
  strips, sticker, `pop_in`, `change_scene`).

## 4. Author data, arenas and art

The framework ships `tools/generate-assets.py`, `tools/art/*` (raster,
sprites, uikit, crew, arenas + theme painters under `tools/art/themes/`) and
authoring helpers (`tools/authoring/{author-io,map-builder,arena-gates}.gd`,
`tools/authoring/steps/{author-input,author-tuning}.gd`). Kickback! keeps its
own authoring under `tools/authoring/` (`author-entry.gd` runs tuning, input,
specs, arenas, modes, campaign) as the worked reference; the template ships a
minimal `modules/<game>/authoring/author-entry.gd`.

- Arenas: 32 × 18 tiles of 32 px, mirrored wrapping arenas carved with
  `MapBuilder.filled_half`, spawns as cell lists, checked with
  `ArenaGates.problems(spec, true, true, false, 2)` (base gates, 2×2 clearance
  graph, `ArenaRules` edge gaps/placement, `ArenaOpenness`, growth 1–2 steps
  and the strict monster never-stuck probe). Draft with
  `tools/dev/arena-draft.gd`, report with `tools/dev/arena-report.gd`.
- Themes: `modules/arenas/themes/<classic|kitchen|sun>/<name>/{atlas.png,
  background.png,theme.tres}`; paint new ones in `tools/art/themes/` and
  register them in your theme defs. `markers` on `ArenaSpec` carries
  named points for mode code.
- Balls/enemies: data resources (`BallSpec` has `behavior = &"boomerang"`,
  `return_delay`, `return_accel` and optional custom `sprite`).
- Art is generated by Python under `tools/art/` (standard library only; OGG
  needs `ffmpeg`). The shared Go Crew sheet lives in `modules/players/art/`
  (12 avatars × 18 frames: IDLE..CLING, WIN, LOSE, WAVE) with costume sheet
  overrides and colour-blind patterns; every game keeps it. Run `--import`
  after generating so Godot picks up new PNGs and `class_name` scripts.

## 5. Tests, contract tests and checks

- Tests live in `modules/<mode>/tests/test_*.gd`, extend `TestKit`, and are
  discovered automatically by `tools/run-tests.gd` under `core/` and
  `modules/`. Keep a test file per mode's rules.
- The template's `tests/test_contract.gd` is the new-game contract: it checks
  that `project.godot` points at the shared main menu and existing
  `default_profile` / `mode_catalog` resources, the shared framework folders
  exist, every catalog entry resolves to an existing scene/ruleset, the
  Teamshot ruleset stub loads, its arena passes the shared arena gates and
  the shared Teamshot director really starts a round on it by data, the
  module is declared in `tools/framework.json`, and the marketing plan JSON
  and `docs/marketing-plan.md` are in place. Keep it passing (and extend it
  with your game's own contracts).
- Run the checks:

```bash
python tools/lint-structure.py
./engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://tools/run-tests.gd -- test_contract
./engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://tools/run-tests.gd   # every test
python tools/check-warnings.py
```

- Keep a `tools/check.sh` with a fast subset and a full run (import, authoring,
  lint, warnings, all tests), like the reference game.

## 6. Marketing and release placeholders

- Rewrite `tools/dev/marketing-plan.json` for the game (shots with ids,
  capture args and captions; the `store` block with app name, short and long
  description, features, tags, genres) and fill in
  `docs/marketing-plan.md`.
- Add your mode's scene keys to `tools/dev/capture.gd` so shots and clips can
  drive it, then run `python tools/dev/marketing.py` (details in
  `docs/marketing.md`): stills, clips, showcase montage, Steam capsules and
  store text, `--hires` 1920 × 1080 stills, `--only variants` A/B capsules and
  `--pack` press kit.

## 7. First-day checklist

- [ ] `project.godot` in place with game name, description,
      `[giveandgo] default_profile` and `mode_catalog`
- [ ] framework pulled; `--import` and `author-resources.gd` succeed
- [ ] `python tools/lint-structure.py` passes; `tools/framework.json` lists
      every mode module
- [ ] mode catalog authored (game mode row + Teamshot row by data)
- [ ] template `tests/test_contract.gd` passes (rename/keep it)
- [ ] the game mode scene runs from the main menu through the shared login
- [ ] pause menu, settings, results and gamepad/keyboard navigation work
- [ ] rules for the mode live in a test file; a `TeamshotRuleset` resource
      exists for the game's arenas, balls and monsters
- [ ] `docs/franchise-plan.md` rules followed: shared stage and shell, Go
      Crew sheet and team-cloth tint, Pop Ticket motif, the shared verbs
- [ ] `tools/dev/marketing-plan.json` rewritten; `python tools/dev/marketing.py`
      records `docs/media/marketing/`
- [ ] shared improvements pushed back to the framework repo
