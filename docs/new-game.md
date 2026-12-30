# Starting a new Give & Go game on the framework

This checklist takes an empty folder to a playable first mode on
`giveandgo-engine`. Read [`series-kit.md`](series-kit.md) for the audit of
what to reuse and [`architecture.md`](architecture.md) for how the pieces fit
(the docs are written from Kickback!'s point of view; the framework sections
apply to every game).

**Before any work on a game, update its framework checkout:**
`git -C giveandgo-engine pull --ff-only`, then `python tools/sync-framework.py
status` and `python giveandgo-engine/sync_framework.py pull . --force` when the
framework is ahead. Never start or hand off work with the framework out of
sync.

## 1. Put the project together

```bash
git clone https://github.com/Pandaqi/giveandgo-engine.git my-game/giveandgo-engine
cd my-game
python giveandgo-engine/sync_framework.py pull . --project
./engines/godot-v4.8.exe --headless --path . --import
```

- `pull` copies `core/`, the shared `modules/` (`arenas` including all 10
themes, `balls`, `goals`, `players`, `enemies`, `stage`, `lobby`), `skills/`,
the shared `tools/` (including the full art toolkit and world-map generator)
and docs, plus `tools/lint-structure.py`, this page, `.gitignore`,
`tools/sync-framework.py` and `tools/author-resources.gd` (a starter runner to
adapt).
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
- **Teamshot for free:** the shared co-op mode already lives in
  `modules/lobby/teamshot/` (menu row `teamshot`, login row, capture scene
  key `teamshot`). A new game only authors its own `TeamshotRuleset`
  resource (id, title, subtitle, arena/ball/enemy spec paths) in its own
  `tools/authoring/` (Kickback! uses `author-specs.gd`, `_teamshot()`).
  No new Teamshot code.
- The mode scene reads `LobbySession.apply_to(hub, picks)` and clears the
  session when done (`LobbySession.clear()`).

## 4. Author data

The framework already ships the shared art generator and authoring helpers
(`tools/generate-assets.py`, `tools/art/*`, `tools/authoring/{author-io,
author-input,author-tuning,author-specs,map-builder,arena-gates}.gd`).
Game-specific authoring stays in the game; Kickback! keeps its own
`tools/authoring/{author-entry,author-arenas,author-campaign,arena-campaign}.gd`
and `tools/author-resources.gd` as the worked reference. Read them before you
write your own:

- `tools/author-resources.gd` + `authoring/author-entry.gd` run every step in
  order (tuning, input, specs, arenas, campaign) and save the resources.
- `author-tuning.gd` writes the default tuning profile (`TuningStore.load_default()`
  reads it) and the presets; `author-input.gd` writes the input catalog.
- `author-specs.gd` defines the reference cast (balls, monsters, gates) and
  the `ThemeDef` list for all 10 arena themes. Add your own spec types there
  or in a new authoring step.
- `map-builder.gd` carves a filled half-map and mirrors it; `arena-gates.gd`
  is the single arena gate set (base gates, clearance, `ArenaRules`,
  `ArenaOpenness`, growth 1–2, monster probe). Draft layouts with
  `tools/dev/arena-draft.gd` and report them with `tools/dev/arena-report.gd`.
- Art is generated by Python under `tools/art/` (standard library only; OGG
  encoding needs `ffmpeg`). Five reference themes live in `themes_extra.py`
  and `themes_more.py`, with `themes_classic.py` as the reference standard;
  `worldmap/` shows the tiled, layered campaign map (spritesheets + editable
  layout JSON); `crew/` generates the shared 12-avatar **Go Crew** player
  sheet, which every game keeps (rules: `docs/franchise-plan.md` section 7).
  Run `--import` after generating so Godot picks up new PNGs and
  `class_name` scripts.

## 5. Add tests and checks

- Tests live in `modules/<mode>/tests/test_*.gd`, extend `TestKit`, and are
  discovered automatically by `tools/run-tests.gd` under `core/` and
  `modules/`.
- Keep a `tools/check.sh` with a fast subset and a full run (import,
  authoring, lint, all tests), as in the reference game.
- `python tools/check-warnings.py` compiles every script under `core/`,
  `modules/` and `tools/` with every warning treated as an error.

## 6. Keep the framework in sync

The framework stays a separate git repository inside your project. **Start
every work session by updating it:** `git -C giveandgo-engine pull --ff-only`,
then `python tools/sync-framework.py status`; when the framework is ahead, run
`python giveandgo-engine/sync_framework.py pull . --force`. When you improve
something shared (a core service, a shared module, a tool), push it back:

```bash
python tools/sync-framework.py push     # mirror game -> framework
python tools/sync-framework.py status   # must report: in sync
git -C giveandgo-engine add -A
git -C giveandgo-engine commit -m "Describe the improvement"
git -C giveandgo-engine push
```

Shared paths vs framework-only files are listed in
`giveandgo-engine/framework-files.json`. Other games update with
`git -C giveandgo-engine pull` plus
`python giveandgo-engine/sync_framework.py pull . --force`.

## 7. First-day checklist

- [ ] `project.godot` in place; game name and description set
- [ ] framework cloned and pulled; `--import` succeeds
- [ ] `python tools/lint-structure.py` passes
- [ ] `tools/framework.json` lists every mode module
- [ ] `MainMenu.ENTRIES`, `MODE_BY_ID` and `LoginScreen.MODES` updated
- [ ] first mode scene runs from the main menu through the shared login
- [ ] `docs/franchise-plan.md` rules followed: shared stage and shell, Go
  Crew sheet and team-cloth tint, Pop Ticket motif, the shared player verbs
- [ ] `tools/dev/marketing-plan.json` rewritten for this game (shots and
  `store` block); `python tools/dev/marketing.py --only ui` records the first
  stills and `--only capsules` redraws the key art, capsules and store text
  under `docs/media/marketing/` (`docs/marketing.md`)
- [ ] a `TeamshotRuleset` resource for the new game's arenas, ball and
  monsters
- [ ] pause menu, settings, results and gamepad/keyboard navigation work
- [ ] a test file exists for the mode's rules
- [ ] shared improvements are pushed back to the framework repo
