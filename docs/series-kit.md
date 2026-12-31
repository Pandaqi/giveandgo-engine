# Series kit: re-using the framework for the next game

Kickback! is the first game of the **Give & Go** franchise; **Foodball** is
the second game (sibling project `../foodball`, built on the same engine submodule,
framework), and Comeback! is the next prototype. The franchise
constitution, names, shared rules, crew and roadmap live in
[franchise-plan.md](franchise-plan.md); this page records the audit of
how reusable the framework actually is, what was improved to make a new game
cheap, and the exact steps for building the next one. The step-by-step
checklist now lives in the framework-only `docs/new-game.md` and the runnable
`template/` project.

## Audit: what a new game can reuse as-is

| Need | Where it lives | Reuse |
| --- | --- | --- |
| Tile arena, wrapping gaps, carving + mirroring, arena gate rules | `modules/arenas/` (`ArenaSpec`, `ArenaRules`, `MapBuilder`), `tools/authoring/arena-gates.gd` | as-is; add a campaign arena entry in `arena-campaign.gd` (or build one in `author-arenas.gd`) |
| Actors, ball physics, body kicks, swept contacts, catch, 360° aim/throw, stomp, respawn | `modules/players/`, `modules/balls/`, `modules/stage/` | as-is |
| Player avatars: **The Go Crew** (12 avatars, 18-frame 44 px sheet with WIN/LOSE/WAVE poses, team-colour shader, colour-blind patterns, tinted portraits) | `modules/players/`, `tools/art/crew/` | as-is; a new avatar is a roster entry in `roster_a.py`/`roster_b.py`, a name in `sheets.py` + `PlayerAnim.CHARACTER_NAMES`, and the crew tests; a costume is an optional sheet override (`set_costume`, `set_crew_costume`) |
| Shared mode: **Teamshot** (one team score, shared lives, pass chain, ranks, HUD, tune section) + seeded **Teamshot of the Week** and local leaderboard | `modules/lobby/teamshot/`, `modules/lobby/session/` (`ModeCatalog`, `ModeDef`, `TeamshotWeekly`, `TeamshotLeaderboard`) | as-is; author one `TeamshotRuleset` resource per game (`data/kickback.tres`, `data/comeback.tres`, and Foodball's `teamshot.tres` are the examples) and author the game's `ModeCatalog` rows (game mode, Teamshot, weekly row); no menu or login code changes |
| Replay and clip export: `PlayerIntent` tapes, playback, GIF/WebM | `core/fx/replay.gd`, `core/fx/replay-export.gd`, `tools/dev/capture.gd` (`replay=`, `gif=`, `webm=`) | as-is |
| Accessibility: screen shake, flash strength, colour-blind team patterns, large text, toggle aim, swapped pad buttons | `core/settings/game-settings.gd`, `SettingsPanel`, `GameChrome.apply_match_rules` | as-is; a mode calls `apply_match_rules` and reads `UiKit.text_scale` |
| Marketing kit: stills, clips, showcase + vertical/square montage, captioned README, Steam capsules/key art, store text, `--hires` stills, A/B capsule variants, `--pack` press kit | `tools/dev/marketing.py`, `tools/dev/marketing-plan.json`, `tools/dev/capture.{sh,gd}`, `bot-pilot.gd`, `bot-nav.gd`, `tools/dev/steam-art.gd` | as-is; rewrite the `shots` list and the `store` block in `marketing-plan.json` for the new game (`capture.gd` also takes any GameStage scene by `res://` path, a `ruleset=` and a `kitchen=` key) |
| Enemies + behaviours (slime, bat, shellback, spitter, grub, mole, crow, wisp, pod) | `modules/enemies/` | as-is; data-driven specs + behaviour scripts: add a behaviour script, register it in `EnemyBehaviors` and fill an `EnemySpec` (mobility category, special-move fields, optional `try_dodge` / `on_defeated` hooks) |
| 14 arena themes (tiles + backdrops: 10 classic, 3 bistro kitchens for Foodball, Sun Temple for Comeback!) and the tiled world-map toolkit | `modules/arenas/themes/{classic,kitchen,sun}/`, `tools/art/arenas.py`, the `tools/art/themes/` painter package, `tools/art/worldmap/` | as-is: the 10 classic themes are reference looks Kickback! uses; the world-map generator and layout JSON show how to build a layered tilemap world |
| Gates/boons (speed, ward, extra ball) | `modules/goals/` | as-is; add a `GoalSpec` + small rule hook for new boons |
| Shared stage, feedback, camera, hit-stop, audio, input hub, debug | `modules/stage/game-stage.gd`, `core/{input,fx,audio,tuning}/` | as-is |
| Mode shell: pause menu, join cards, results panel, debug/tuning chrome | `core/ui/{pause-menu,join-cards,results-panel}.gd`, `modules/stage/game-chrome.gd` | as-is |
| Main menu, one shared login screen, session hand-off, versus + teamshot modes | `modules/lobby/` (`MainMenu`, `LoginScreen`, `LobbySession`, `VersusRules`, `teamshot/`) | as-is; add an entry in `MainMenu.ENTRIES` and reuse the login + `LobbySession` for a new play mode; Teamshot only needs ruleset data |
| Screen + HUD look (panels, cards, plates, ribbons, bubbles, buttons, keycaps, icons, fonts) | `core/ui/ui-kit.gd`, `core/ui/ui-theme.gd`, `core/ui/art/` | as-is; restyle only the new mode's HUD |
| Series motif (Pass Ticket): finish-line checker/dither bands (`finish_band.png`), bottle-cap ball seal, twin-chevron pass mark, stickers, halftone, loading fades, checker bouncy pads | `core/ui/pop-style.gd`, `tools/art/uikit.py`, `tools/art/uikit_marks.py`, `tools/art/arenas.py` | as-is for every game in the series; call `PopStyle` from each new screen (`add_finish_edges`, `add_finish_band`, `add_pass_loop`, `add_burst`); nothing rotates |
| Tuning sections, presets, live panel | `core/tuning/` | as-is; a mode adds its numbers via `TuningProfile.extra_sections` |
| Ball types and ball behaviour | `modules/balls/ball-spec.gd`, `behaviors/` | data + registry: a new flight rule is one `BallBehavior` script |
| Flow / skill meter | `core/math/flow-meter.gd`, `modules/campaign/flow/flow-rules.gd` | meter as-is; copy the rules table for new skill events |
| World map, levels, modes, unlocks, links to side modes | `modules/campaign/` (`CampaignSpec`, `LevelSpec`, `ModeSpec`, `ModeLink`) | as-is; any mode built on `StageLayout` works as a `LevelSpec` |
| Test kit + runner | `core/testing/test-kit.gd`, `tools/run-tests.gd` | as-is |

## Shared framework repository

The franchise is **Give & Go** (the first game is *Kickback!*; the name is the
pass-and-move play: give the ball, then go). Its reusable part is the engine repo,
[`Pandaqi/giveandgo-engine`](https://github.com/Pandaqi/giveandgo-engine). Every
game repo clones it into itself as a git submodule at its root:

```
workspace/
  giveandgo-engine/     the engine repo (canonical checkout)
  kickback/             reference game; giveandgo-engine/ is a submodule
  foodball/             second game;   giveandgo-engine/ is a submodule
  mygame/               a new game;    giveandgo-engine/ is a submodule
```

Games use the submodule directly at `res://giveandgo-engine/...`; there is no
copy, mirror or sync script. The engine holds `core/`, the shared modules
(`arenas`, `balls`, `enemies`, `goals`, `lobby`, `players`, `stage`),
authoring helpers, the art toolkit and generic theme builder, the Go Crew
generator (Kickback! owns the tiled world-map generator in `kickback/tools/art/worldmap/`), the shared generator and dev
pipeline (`capture`, bots, `marketing.py`, `steam-art`, arena tools), checks,
skills, docs, the template and the reference data (input catalog, reference
profile + presets, reference cast specs, Duel Court arena + theme).

A new game adds the submodule and copies the template skeleton:

```bash
mkdir my-game && cd my-game && git init
git submodule add https://github.com/Pandaqi/giveandgo-engine.git giveandgo-engine
# then follow ../giveandgo-engine/docs/new-game.md (template/README.md)
```

**Every agent working on a game starts with the engine:** update the submodule
(`git submodule update --init --recursive`, then
`git -C giveandgo-engine pull --ff-only`). After changing a shared file, commit
and push `giveandgo-engine`, then commit the new submodule pointer
(`git add giveandgo-engine`) in the games. `tools/dev/marketing-plan.json` is
per game (Kickback! keeps a full example plan).

## What was improved in this pass

- **Shared Give & Go identity.** The flower/cloud puff is replaced by the
  **Pass Ticket** language: finish-line bands (two checker rows fading into
  dither) at the top and bottom of screens, HUDs, loading transitions and
  capsules; the **ball seal** (bottle-cap badge) behind titles; the
  **twin-chevron pass mark** (`>>`, mirrored on the right) built from
  `tools/art/uikit_marks.py` and `PopStyle`; banners are level and nothing
  rotates. Marketing art (`steam-art.gd`) frames ONE clean real in-arena
  still per piece (real cooks, 1x1 customers and dishes inside the arena,
  integer zoom, no pasted sprites) with title, short line, players ribbon,
  finish bands, ball seal and pass mark; layouts a (Ticket Band), b (Big
  Type) and c (Ticket Stub).
- **Thicker, brighter outlines.** `PixelOutline` defaults to a 4 px ink rim,
  5 px for actors, and `important_material(accent, width)` adds a bright 3 px
  halo: players and customers pop out of the arena at a glance (team-colour
  halo for cooks, gold/red for good and bad customers), thrown items get a
  physics-coloured halo (pink sticky, cyan bouncy, gold soft, green poison,
  all fully opaque), and scenery stations use 3 px.
- **Items with their own physics.** `BallSpec.restitution_scale` (0 = thud,
  1 = standard, >1 = bouncy) and the new `StickyBallBehavior`
  (`BallSpec.behavior = &"sticky"`) let a game make most items soft or
  sticky and only a select few bouncy; `BallBehavior.on_surface_hit` is the
  hook for new surface rules.
- **Data-driven customers and progression in Foodball.** Eight customer
  rows with `pair`, `exact_only`, `no_poison` and penalty scale fields, a
  recipe book saved in `user://foodball-recipe-book.cfg`, one new mechanic
  per kitchen (per-kitchen tutorial step ids, rule hints per arrival), 32 px
  1x1 tile customers, kitchen pests and three unique non-mirrored arenas
  with tables, chairs, door gaps, pests and kitchen markers checked by the
  engine placement rules. Shared engine pieces added with it: `modules/placement/`
  (rules, solver, live `PlacementSet`), `modules/pathing/` (`PathGrid` +
  `PathFollower`, `PathRoute` + `RouteFollower`), `PlayerGate` (`min_players`
  gating) and clean-pass tracking on `Ball`.
- **Mode links are data.** `ModeLink` (`modules/campaign/specs/mode-link.gd`,
  `title` + `scene_path`) lives in `CampaignSpec.links`. `WorldMap` no longer
  knows arcade or lab; it emits `link_requested(scene_path)` and the director
  loads the guarded scene. A new side mode is one link entry in
  `author-campaign.gd`, no world-map or director code.
- **Ball behaviours are a registry.** `BallSpec.behavior` selects a
  `BallBehavior` via `BallBehaviors.create` (`standard`, `boomerang`).
  The boomerang is the reference implementation: throws fly for
  `return_delay`, then home back to the thrower with `return_accel`, pass
  through the owner's body, and can be caught or re-kicked. A new ball type is
  a `BallSpec` in `author-specs.gd`; a new flight rule is one script added to
  the match in `ball-behaviors.gd`.
- **Modes can ship tunables without touching core.** `TuningProfile.extra_sections`
  appends any `Resource` sections after the seven built-ins; `get_sections()`
  feeds the tuning panel and the preset store automatically, and
  `ensure_valid()` drops nulls. A mode builds its section resource, appends
  it to the profile, done.
- **Reusable charge meter.** `FlowMeter` (`core/math/flow-meter.gd`) is pure
  rules: `add(amount)` carries overflow, `fraction()`, `surges`, `reset()`.
  The campaign's FLOW meter is `FlowMeter` + `FlowRules` + `FlowRun`.
- **Debug text is opt-in per mode.** `GameChrome.debug_visible()` gates debug
  text in campaign, arcade and lab; a new mode gets the same guard for free.
- **Reused input buffers.** `GameStage.poll_inputs()` fills one reusable
  `_aim_origins` dictionary per poll instead of allocating a fresh one every
  tick, and `UiKit` styles are cached so shared UI costs nothing per screen.
- **One UI kit, fewer boxes.** Every screen builds from `UiKit` styles
  (nine-patch panel/card/plate/ribbon/bubble/buttons/keycaps, tinted icons,
  `heading`, `caption`) on the pixel theme. Information sits directly on the
  screen with an outline or shadow wherever it can; boxes are kept for things
  that really group (cards, modal boards, popups). New modes should use the
  same vocabulary instead of styling controls by hand.

## Audit: what still costs work for a new game

- **Module allow-list is explicit.** A new mode folder must be added to
  `ALLOWED` in `tools/lint-structure.py` (plus `NAV_PATHS` if other modes
  link to it). That is deliberate: the dependency law is reviewed.
- **A mode still brings its own director.** `TargetRushDirector`, `Lab` and
  `CampaignDirector` each own their mode's state machine, HUD and rules.
  The shared parts are the stage, actors, data resources and chrome, not the
  game loop itself.
- **Results text is campaign-shaped.** `RunReport` builds the campaign lines;
  another mode with a scoring run can call `ResultsPanel` directly (arcade
  already does) or pass `extras` lines like campaign does.
- **Art generators are per theme.** New arena themes are new painters under
  `tools/art/` using `arenas.py` helpers; monsters and balls are tinted shared
  greyscale sheets (recolouring is free, new silhouettes are generator work).
  The Go Crew is a full-colour sheet whose neutral grey team-cloth pixels take
  the player colour, with the same rule in the shader and in `PlayerPortrait`;
  its rules are in `franchise-plan.md` section 7.
- **Navigation is by guarded scene paths** (`ResourceLoader.exists`), not a
  scene registry. Links are data, but other modes still name each other's
  `res://modules/<mode>/<scene>.tscn` path strings inside `NAV_PATHS`.

## Recipe: the next game (worked example: Foodball in `../foodball`)

The full checklist is `docs/new-game.md` with the runnable `template/`
project (mode skeleton, Teamshot ruleset stub, marketing plan, contract
tests). Foodball in `../foodball` is the worked example of this recipe on the
shared framework. Short form:

1. **Module skeleton.** Copy `template/modules/mygame/` (or `modules/arcade/`)
   to `modules/<mode>/`. Keep the root scene pattern: a director script +
   `GameChrome` + `GameStage` + a HUD root. Rename the classes. Declare the
   mode rows in the game's `ModeCatalog` (`tools/dev/framework.json` +
   `modules/<mode>/data/modes.tres`) so the shared menu and login screen
   launch it.
2. **Register the module.** Declare the module and its allowed modules plus
   `nav_paths` in `tools/framework.json` (the lint reads it; the template ships
   `"mygame": ["stage", "arenas", "players", "balls", "enemies", "lobby"]`).
3. **Data first.** Add any new resources (e.g. dish specs) as `@export`
   scripts in `modules/<mode>/`, and author them in
   `modules/<mode>/authoring/author-entry.gd` (`tools/author-resources.gd`
   finds it automatically).
4. **Tunables.** If the mode has numbers, make `<Mode>Tune extends Resource`
   (as `FoodballTune` does), append it to the shipped profile's
   `extra_sections` in your authoring script; the tuning panel and presets
   pick it up with no further code.
5. **Arena.** Add the layout to `arena-campaign.gd` (campaign: 1–3 wrap gaps
   per axis, pad headroom, spike placement, strict monster probe and grown
   1–2 gates from `arena-gates.gd`) or build it in `author-arenas.gd`
   (side-mode arenas can stay walled like arcade). Draft with
   `tools/dev/arena-draft.gd` before authoring. It is a `StageLayout`
   resource, so the same arena works in the lab too.
6. **Link it.** The mode is picked on the main menu through the shared login
   (`LobbySession`). To also list it in the world map's top-right link row,
   add a `ModeLink` (`title = "..."`, `scene_path = "res://modules/<mode>/<mode>.tscn"`)
   to `CampaignSpec.links` in `author-campaign.gd`; the director navigates
   through the guarded loader.
7. **Boons/balls.** Reuse the goal gates as they are, or add a `GoalSpec` +
   a small `StageContacts.on_goal_triggered` branch. For a boomerang-style
   item, set `BallSpec.behavior = &"boomerang"`; for a new flight rule, add
   one `BallBehavior` script and a `match` arm in `BallBehaviors.create`.
8. **HUD and screens.** Build the HUD from `UiKit` (`heading`, `caption`,
   `style_bar`, `keycap_style`, `ribbon_style`) with unboxed elements;
   `JoinCards`, `PauseMenu`, `ResultsPanel` and `GameChrome` already work.
9. **Skill rewards.** If the mode wants a flow meter, reuse `FlowMeter` and
   copy `FlowRules`/`FlowRun` with the mode's own skill events and rewards
   (extra time, shield, revive, bonus delivery).
10. **Tests.** Add `modules/<mode>/tests/test_<mode>.gd` with `TestKit`;
    `tools/run-tests.gd` discovers it automatically. Keep the template's
    `test_contract.gd` passing. Run `bash tools/check.sh full`.

Steps 1–2 and 6 are bookkeeping; 3–5 are data/authoring; only 1, 3 and 8
contain real new code. A boomerang round is cheaper still: the ball behaviour
already ships, so it is a mode folder + link entry + arena.

## Checklist for anything added to the kit

- Numbers in a tune section or spec resource, never hard-coded in a rule
  script; add a live-tunable section through `extra_sections` if it belongs
  to a mode.
- No new cross-module class references; share through `core/` or `stage/`
  (or put the shared piece in `stage/` or `core/` if two modes need it).
- Keep files under 500 lines and folders under 10 entries; put helpers in
  their own small scripts.
- Use `UiKit` styles; do not hand-roll `StyleBoxFlat` colours in a screen.
  Reuse the Pass Ticket motif through `PopStyle` (finish-line bands, ball
  seal, twin-chevron pass mark, sticker, `pop_in`, `change_scene`) so every
  screen of every game stays recognisable.
- Play modes go through the shared `MainMenu` and `LoginScreen`; never add a
  second login or lobby screen inside a mode.
- New navigation edge: add the scene path to `NAV_PATHS` and guard the load
  with `ResourceLoader.exists`.
