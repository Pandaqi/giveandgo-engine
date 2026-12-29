# Starting a new game on the framework

This checklist takes an empty folder to a playable first mode on
`towerfall-like-games`. Read [`series-kit.md`](series-kit.md) for the audit of
what to reuse and [`architecture.md`](architecture.md) for how the pieces fit
(the docs are written from Kickback!'s point of view; the framework sections
apply to every game).

## 1. Put the project together

```bash
git clone https://github.com/Pandaqi/towerfall-like-games.git my-game/towerfall-like-games
cd my-game
python towerfall-like-games/sync_framework.py pull . --project
./engines/godot-v4.8.exe --headless --path . --import
```

- `pull` copies `core/`, the shared `modules/` (`arenas`, `balls`, `goals`,
  `players`, `enemies`, `stage`, `lobby`), `skills/`, the shared `tools/` and
  docs, plus `tools/lint-structure.py` and this page.
- `--project` copies `template/project.godot` to `project.godot` when there
  is none. Set `config/name`, `config/description` and the window title.
  Keep `physics_ticks_per_second=120`, `physics_interpolation=true`,
  `viewport 1280x720`, `stretch/mode="canvas_items"` and the GDScript warning
  flags: the framework's tests and UI assume them.
- Put Godot 4.8 under `engines/` (already ignored by `.gitignore`) or call
  your own binary below.

## 2. Create a mode module

A mode is a folder under `modules/<mode>/` with a director script, a
`.tscn` root that runs it, a HUD and tests. `modules/lobby/versus/` is the
smallest complete worked example:

```
modules/versus/versus.tscn            [node name="Versus" type="Node"] + script
modules/versus/versus-director.gd     class_name + State enum, _build(), _restore_session(), _physics_process()
modules/versus/versus-hud.gd          unboxed HUD built from UiKit
modules/versus/versus-rules.gd        pure rules, no nodes
modules/versus/tests/test_versus.gd   TestKit integration tests
```

The director pattern:

1. Load `profile` (`TuningStore.load_default()`) and `catalog`
   (`InputCatalog.load_default()`), honouring optional test overrides.
2. Create `GameStage`, add it, call `stage.setup(profile, catalog)`,
   `stage.set_arena(your_arena)`.
3. Add `GameChrome`, call `chrome.setup(profile, catalog, "<side link label>")`
   and connect pause/restart/settings/profile/leave signals.
4. Restore the seats chosen on the shared login screen:
   `LobbySession.apply_to(stage.input_hub, picks)` and apply each player's
   skin (`PlayerPicks` + `Player.apply_skin`).
5. Add a `CanvasLayer` with your HUD and a `ResultsPanel`; call
   `chrome.apply_match_rules(stage, playing, aim_assist)` every time state,
   settings or mode change.
6. Tick in `_physics_process`, poll menu input with `MenuKeys`, and finish
   with `ResultsPanel.open(..., actions, columns)`.

Rules of the house (enforced by `tools/lint-structure.py`):

- A mode may use `core/` and the lower modules listed for it; modes never use
  each other's classes. Navigation between modes goes through guarded scene
  paths (`ResourceLoader.exists`) only.
- Files stay under 500 lines; folders hold at most 10 entries (sidecars do
  not count).
- Numbers live in tuning sections (`Resource` with `@export`s) or spec
  resources, never hard-coded in rule code. A mode adds its own numbers by
  appending a section resource to `TuningProfile.extra_sections`; the tuning
  panel and presets pick it up automatically.
- Screens use `UiKit` styles and the `PopStyle` motif (pop burst, checker
  strips, sticker, `pop_in`, `change_scene`).

## 3. Register the module

Create `tools/framework.json` at the project root:

```json
{
  "modules": {
    "versus": ["stage", "arenas", "players", "balls", "lobby"]
  },
  "nav_paths": {
    "lobby": ["versus"],
    "versus": ["lobby"]
  }
}
```

`tools/lint-structure.py` reads it and merges it into its allow-list. Then
wire the mode into the shared menu and login screen:

- `modules/lobby/main-menu.gd`: add an entry to `ENTRIES`
  (`{"id": &"versus", "label": "VERSUS", "note": "..."}`) and add the id to
  the login arm of `activate()` (next to `&"campaign", &"versus", &"arcade"`):
  it calls `LobbySession.choose_mode(id)` and opens the shared login scene
  `res://modules/lobby/login.tscn`, which hands `LobbySession.chosen_mode()`
  to the mode scene. Keep `MODE_BY_ID` in step.
- `modules/lobby/login-screen.gd`: add a `MODES` entry with `subtitle`,
  `ready` text, the mode's `scene` path and `min_players`.
- The mode scene reads `LobbySession.apply_to(hub, picks)` and clears the
  session when done (`LobbySession.clear()`).

## 4. Author data

The reference game keeps its pipeline in `tools/authoring/` and
`tools/generate-assets.py`; copy those files as a starting point:

- `tools/author-resources.gd` + `tools/authoring/author-entry.gd` run every
  authoring step in order (tuning, input, specs, arenas, campaign).
- `author-tuning.gd` writes `core/tuning/data/kickback-default.tres` and the
  presets. Keep the profile's extension `.tres`; `TuningStore.load_default()`
  reads it.
- `author-input.gd` writes `core/input/data/input-catalog.tres`.
- `author-specs.gd` defines the reference cast (balls, monsters, gates) and
  the theme resources. Add your own spec types here or in a new authoring
  step, and register it in `author-entry.gd`.
- `map-builder.gd` carves a filled half-map and mirrors it. `arena-gates.gd`
  is the single arena gate set (base gates, clearance, `ArenaRules`,
  `ArenaOpenness`, growth 1–2, monster probe). Draft layouts with
  `tools/dev/arena-draft.gd`, report them with `tools/dev/arena-report.gd`.
- Art is generated by Python under `tools/art/` (standard library only;
  OGG encoding needs `ffmpeg`). Copy `sprites.py`, `player_sprites.py`,
  `uikit.py`, `arenas.py` and add a theme painter per arena look, then run
  `--import` so Godot picks up new PNGs and `class_name` scripts.

## 5. Add tests and checks

- Tests live in `modules/<mode>/tests/test_*.gd`, extend `TestKit`, and are
  discovered automatically by `tools/run-tests.gd` under `core/` and
  `modules/`.
- Keep a `tools/check.sh` with a fast subset and a full run (import,
  authoring, lint, all tests), as in the reference game.
- `python tools/check-warnings.py` compiles every script under `core/`,
  `modules/` and `tools/` with every warning treated as an error.

## 6. Keep the framework in sync

The framework stays a separate git repository inside your project. When you
improve something shared (a core service, a shared module, a tool), run:

```bash
python tools/sync-framework.py status   # what changed
python tools/sync-framework.py push     # mirror game -> framework
git -C towerfall-like-games add -A
git -C towerfall-like-games commit -m "Describe the improvement"
git -C towerfall-like-games push
```

In the other games, either pull the framework repo
(`git -C towerfall-like-games pull`) and run
`python towerfall-like-games/sync_framework.py pull . --force`, or copy the
changed shared files directly. Shared paths vs framework-only files are
listed in `towerfall-like-games/framework-files.json`.

## 7. First-day checklist

- [ ] `project.godot` in place; game name and description set
- [ ] framework cloned and pulled; `--import` succeeds
- [ ] `python tools/lint-structure.py` passes
- [ ] `tools/framework.json` lists every mode module
- [ ] `MainMenu.ENTRIES`, `MODE_BY_ID` and `LoginScreen.MODES` updated
- [ ] first mode scene runs from the main menu through the shared login
- [ ] pause menu, settings, results and gamepad/keyboard navigation work
- [ ] a test file exists for the mode's rules
- [ ] shared improvements are pushed back to the framework repo
