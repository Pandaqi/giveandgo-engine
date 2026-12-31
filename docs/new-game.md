# Starting a new Give & Go game

A new game is its own git repository that consumes `giveandgo-engine` as a
git submodule. Nothing is copied or synced: the game uses the engine directly
at `res://giveandgo-engine/...` and keeps only its own modes, data and art.

## 0. Repository layout

```
workspace/
  giveandgo-engine/     the engine repo (Pandaqi/giveandgo-engine)
  kickback/             reference game: submodule giveandgo-engine/ + campaign/arcade/lab
  foodball/             second game: submodule giveandgo-engine/ + modules/foodball
  mygame/               your new game
    giveandgo-engine/   git submodule -> https://github.com/Pandaqi/giveandgo-engine.git
    modules/mygame/     your mode module (game, ui, authoring, data, tests, art)
    tools/              your generate-assets.py, authoring/, dev/, check.sh
    data/               your authored catalog, rulesets, themes (or keep it in modules/mygame/data)
    project.godot       points at the engine main menu + [giveandgo] settings
```

1. Make the game repo and add the engine submodule:

   ```bash
   mkdir mygame && cd mygame && git init
   git submodule add https://github.com/Pandaqi/giveandgo-engine.git giveandgo-engine
   ```

2. Copy the skeleton from `../giveandgo-engine/template/` (see
   `template/README.md`) and rename `mygame` to your game id. `.gitmodules`
   records the submodule URL; commit it.

3. Every clone of a game needs the submodule: `git clone --recurse-submodules`
   or `git submodule update --init --recursive`. Keep Godot 4.8 under
   `engines/` (ignored by git).

## 1. What the engine gives you

- `res://giveandgo-engine/core/`: math, input, tuning, fx (incl. the shared
  `PixelOutline`), audio, UI kit, settings, debug, `TestKit`.
- `res://giveandgo-engine/modules/{lobby,stage,arenas,balls,players,enemies,goals}/`:
  main menu, shared login, mode catalog, Versus (Duel Court), Teamshot, the
  stage, tile arenas, balls, players + Go Crew sheet, monsters, bonus gates.
- `res://giveandgo-engine/tools/`: authoring helpers, art toolkit and theme
  builder (`tools/art/arenas.py` + `theme_kit.py`), the generator
  (`generate-assets.py`), capture/bot/marketing pipeline, arena tools and the
  checks (`lint-structure.py`, `check-warnings.py`, `run-tests.gd`).
- Reference data: input catalog, reference tuning profile + presets,
  reference ball/monster/goal specs, Duel Court arena + theme.

Read `README.md` for the full table and `architecture.md` for module rules.

## 2. What your game adds

- **Game module** `modules/<game>/` with director, HUD, rules, scene and
  tests. Use `modules/lobby/versus/` and `modules/foodball/` as examples.
- **Authoring entry** `tools/authoring/author-entry.gd` (or
  `modules/<game>/authoring/author-entry.gd`) with `run() -> bool`. It authors
  your arenas, themes (`AuthorThemes.save_themes`), Teamshot ruleset, mode
  catalog and default tuning profile (based on the engine reference profile).
  Run it through the engine:
  `../engines/godot-v4.8.exe --headless --path . --script res://giveandgo-engine/tools/author-resources.gd`.
- **Your own art:** a `tools/generate-assets.py` importing the engine's art
  modules from `giveandgo-engine/tools/art/` and writing only your game's
  themes/sheets (see Kickback!'s `tools/art/themes/` and Foodball's
  `tools/art/foodball/`). Shared art is generated with
  `python giveandgo-engine/tools/generate-assets.py`.
- **Project settings** (`project.godot`): main scene
  `res://giveandgo-engine/modules/lobby/main-menu.tscn`, icon
  `res://giveandgo-engine/core/art/icon.svg`, and under `[giveandgo]`:
  `default_profile`, `mode_catalog`, `teamshot_ruleset`, optional
  `lab_scene` (sandbox scene shown in the main menu and pause menu).
- **Lint config** `tools/authoring/framework.json` (or `tools/framework.json`):
  modules your game adds with their allowed modules, plus `nav_paths`.
- **Your dev files:** `tools/dev/marketing-plan.json`, optional
  `tools/dev/capture-game.gd` hooks (`scenes()`, `after_boot()`,
  `advance_flow()`, `summary()`, `goals()`), `tools/check.sh`.

## 3. Checks and workflow

```bash
../engines/godot-v4.8.exe --headless --path . --import
../engines/godot-v4.8.exe --headless --path . --script res://giveandgo-engine/tools/author-resources.gd
python giveandgo-engine/tools/lint-structure.py
python giveandgo-engine/tools/check-warnings.py
../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://giveandgo-engine/tools/run-tests.gd
python giveandgo-engine/tools/dev/marketing.py     # media kit from your plan
```

- **Engine first:** before work, update the submodule
  (`git -C giveandgo-engine pull --ff-only`). If the engine repo is ahead,
  `git add giveandgo-engine` and commit the pointer with your work.
- **Engine changes belong to the engine:** edit inside `giveandgo-engine/`,
  commit and push `Pandaqi/giveandgo-engine`, then bump the pointer in every
  game. Never paste shared files into a game folder.
- **Engine vs game:** the engine holds only what games share; a game keeps its
  modes, themes, catalogs, rulesets, art generator and docs.
- **Editing data by hand is not the workflow:** change the game's authoring
  script and re-run authoring. Never edit generated `.tres` directly.

## 4. Checklist

- [ ] Game repo with `giveandgo-engine` submodule and `.gitmodules`.
- [ ] `project.godot` points at the engine menu/icon and sets `[giveandgo]`.
- [ ] Module boundary config in `tools/authoring/framework.json`.
- [ ] Game module + tests; authoring entry; own `generate-assets.py`.
- [ ] `tools/dev/marketing-plan.json` (and optional `capture-game.gd`).
- [ ] README and game docs; `lint-structure.py` and `check-warnings.py` pass.
- [ ] Submodule pointer committed; engine changes pushed to the engine repo.
