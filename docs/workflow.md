# Workflow

Kickback! is developed in a circle of roles. Every role has a skill file in
`skills/roles/<role>/SKILL.md`; the full loop with gates is in
`skills/pipeline.md`.

## The loop in one page

1. **Designer** — rules, feel targets, acceptance notes.
2. **Level designer** — arenas, waves, gates, spawns, mode scaling.
3. **Developer** — modules, resources, authoring scripts, tests.
4. **Art designer / Sound designer** — generators and feedback tuning.
5. **QA engineer** — lint, tests, boot check, pixel check.
6. **Reviewer** — audit against the brief; gaps go back to step 1.

## Changing a number

1. Find the field in `core/tuning/sections/*.gd` (or a spec script in
   `tools/authoring/author-specs.gd` for ball/monster/gate values).
2. Edit the default value there, not in a `.tres` file and not in game code.
3. Regenerate resources and check:
   ```bash
   ./engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd
   bash tools/check.sh fast    # lint + arena/stage/campaign rule tests (~5 s)
   bash tools/check.sh full    # import + author + lint + every test (before handing over)
   ```
4. Feel numbers can also be tried live in game with F2 (tuning panel), then
   copied back into the authoring script.

## Changing an arena

1. Campaign arenas are data: `tools/authoring/arena-campaign.gd` holds one
   entry per level (theme, tight flag, a 16-column left-half ASCII map and
   spawn cells for players, balls and enemies). `ArenaCampaign.make(entry)`
   turns an entry into an `ArenaSpec` via `MapBuilder`; the lab, Duel Court
   and both arcade arenas are built in `tools/authoring/author-arenas.gd`.
   Draft a layout fast with `tools/dev/arena-draft.gd` (key=value header,
   `---`, then the 16-column half map; `probe=all` runs the base and grown
   1–2 monster probes; `gates=` checks gate cells and `monsters=shellback`
   adds extra monster specs, with Shellbacks probed on every standing cell).
   Every arena gate lives once in `tools/authoring/arena-gates.gd`, shared by
   authoring, the report tool and the draft tool (base gates, gate cells,
   growth 1–2 and monster probes). Mossy Ruins (level 1) is the reference
   layout.
2. Every wrapping arena (campaign and lab) needs **1–3 edge gaps per axis**:
   one is the standard (arena 1 has exactly one side gap and one shaft pair),
   two or three only where an arena really needs them. Each gap is a 2–4 tile
   opening on both opposite edges, corners walled, one tile of air behind it,
   and at most 3 tiles deep (`MAX_GAP_DEPTH`): from both wrapped-in edges a
   2 × 2 body must be able to turn out of the lane into open space within that
   many tiles. Arcade arenas stay walled with zero gaps. The rules live in
   `modules/arenas/arena-rules.gd`; authoring prints the summary per arena
   (open %, gaps H/V, depth H/V) and fails on any violation.
3. Placement gates on wrapping arenas: bouncy pads need `MIN_PAD_HEADROOM`
   (5) tiles of clear air straight up, permanent spikes (`^`) need 2 empty
   tiles above them, sit at least 2 tiles (Chebyshev, wrap aware) from every
   player spawn, and an arena holds at most 8 permanent spikes. Use timed
   spikes (`T`) for dynamic hazards: all `T` tiles share one 3.6 s clock (1.8 s
   out, 0.5 s warning glow); they read as solid floor while resting.
4. `modules/arenas/tests/test_arenas.gd` is the hard gate for every shipped
   arena: edge gaps (1–3 per axis, depth at most 3), mirror symmetry, open
   ratio (38–78 %, `tight` at most 62 %), a 2 × 2 clearance graph from every
   ball spawn and the placement gates of step 3. Set `tight=true` on an
   `ArenaSpec` for a tight, Towerfall-style layout.
5. Openness and throwing-line gate (`modules/arenas/arena-openness.gd`,
   tested by `modules/arenas/tests/test_arena_openness.gd`): no 6 × 6 block
   of empty air anywhere (`MAX_EMPTY_SQUARE` is 5), and from every standing
   spot (empty cell, open air above, solid or bouncy floor below) 32 straight
   rays at even angles must give: on average 5+ clear 5-tile rays, 80 %+ of
   spots with two 7+ tile rays, 80 %+ with an 8+ tile ray, 80 %+ that see
   another standing spot 6+ tiles away and 6+ far targets on average. The
   gate measures comfort only; the layout style stays free. Authoring runs
   it on every shipped arena.    `ArenaScale` tries column pairs in score order
   (each with and without a centre stone) and uses the first grown arena that
   passes
   `ArenaRules`, `ArenaOpenness` and clearance; the upper of its two new
   middle rows carries 4-wide bridge stones under the duplicated columns
   (plus the 2-wide centre stone when needed), the lower row stays open.
   On the second step of a tight arena (levels 2–3) the lower row repeats the
   4-wide column bridge (double-row bridge), which keeps slimes safe. If a
   pair fails the 2 × 2 clearance graph, `ArenaScale` also tries a widened
   bridge (the whole span between the duplicated columns joined on the upper
   row, and the lower row too with the double-row bridge) and picks the first
   pair and variant that passes design, openness and clearance; if none
   passes, the step is skipped and the arena keeps its previous size.
   `ArenaScale.grown_problems` checks steps 1–2 (clearance included) for
   authoring; per-level authoring probes every wave monster on the base and
   grown 1–2 arenas (Shellback on every standing cell), and
   `modules/enemies/tests/test_monster_mobility.gd` probes every wave monster
   (spitter skipped) on every campaign arena grown by 1 and 2 steps (the
   targeter probe time budget scales with the arena diagonal and fly speed).
   Quick
   check:
   `./engines/godot-v4.8.exe --headless --path . --script res://tools/dev/arena-report.gd`
   (rules, clearance, openness and grown checks for every shipped arena; pass
   `probe=1` for monster probes and arena `.tres` paths after `--` to check
   other files). The report finds campaign arenas from the level folders, so
   new arenas appear at once.
6. After editing, run authoring, then `bash tools/check.sh fast` (includes
   `test_arenas`), and capture a still to look at the result.

## Starting the next game in the series

- **Workspace layout:** `giveandgo-engine/` is the one framework repo at the
  workspace root. `kickback/` and `foodball/` are sibling game projects, each
  holding a synced copy of the shared files at its own root. A game has no
  nested framework clone.
- **Framework first:** before any work on a game, update the framework repo
  (`git -C ../giveandgo-engine pull --ff-only`) and check
  `python tools/sync-framework.py status`; pull shared files into the game
  with `python ../giveandgo-engine/sync_framework.py pull <game> --force` from
  the workspace root (or `python tools/sync-framework.py pull --force` from
  the game folder) when the framework is ahead. Never start or hand off work
  with the framework out of sync.
- Read [series-kit.md](series-kit.md): it lists what is reusable as-is, what
the kit still lacks, the shared `giveandgo-engine` framework repo
(`Pandaqi/giveandgo-engine`) and the step-by-step recipe for a new game.
The new-game checklist is `docs/new-game.md` (framework only). Foodball, the
second game built on the framework, lives in the sibling project `foodball/`
with its own rules doc `foodball/docs/foodball.md`; this game keeps
[docs/mode-foodball.md](mode-foodball.md) as the original design plan. The
Comeback! prototype plan is [docs/mode-boomerang.md](mode-boomerang.md)
(throw pathing, one-throw combos, catching the return).
- Shared files (anything matched by `../giveandgo-engine/framework-files.json`)
are mirrored into the framework repo: after editing them in Kickback! run
`python tools/sync-framework.py push`, confirm `python tools/sync-framework.py
status` reports in sync, then `git -C ../giveandgo-engine add -A && git -C
../giveandgo-engine commit && git -C ../giveandgo-engine push` before handing
work over. One shared slot is per game: `tools/dev/marketing-plan.json`
mirrors the plan of the game that pushed last, so keep Kickback!'s plan in
sync and do not push from another game.
- New side modes are linked from the world map as data: add a `ModeLink` to
`CampaignSpec.links` in `tools/authoring/author-campaign.gd`, register the
module in `ALLOWED` / `NAV_PATHS` in `tools/lint-structure.py`, and guard the
scene load.
- New ball flight rules go in `modules/balls/behaviors/` and the match in
`ball-behaviors.gd`; new tunables go in a section resource appended through
`TuningProfile.extra_sections`.
- Skill events and rewards: `FlowRules` is the one table of charge, score and
label per kind (copy it for a new mode's meter); `FlowRun` holds the reward
order (bonus life, revive, shield, score).

## Adding a wave or level

- Waves and levels are declared in `tools/authoring/author-campaign.gd`
  (`LEVEL_DEFS`, one entry per level with its waves, gates and loadout).
- Arena tile rows and spawn points come from `tools/authoring/arena-campaign.gd`
  (one `LEVELS` entry per level, in the same order as `LEVEL_DEFS`).
- Run the authoring command, then the tests; authoring runs every gate in
  `arena-gates.gd` (base, grown 1–2, strict monster probe) for the new arena
  automatically, checks that the arena folders match the level dirs one to
  one in order, and probes every wave monster on the grown 1–2 arenas.
  `test_campaign_data_shape` checks the level shape (5+ levels,
  wave counts 5–8, monster coverage); the arena and mobility tests discover
  the shipped arenas from the campaign resource and folders.
- `_validate_gates` in `author-campaign.gd` rejects a gate that is not in open
  air or sits within 80 px (`GATE_CLEARANCE`) of a ball spawn, so no fresh ball
  triggers a boon for free at wave start.

## Adding a monster

1. Add an `EnemySpec` definition in `tools/authoring/author-specs.gd`.
2. Add a behavior script in `modules/enemies/behaviors/` extending
   `EnemyBehavior` and register it in the behavior factory.
3. Add a sprite to `tools/art/sprites.py` and regenerate art, then import.
4. Put the monster into waves in `author-campaign.gd`.
5. Add tests under `modules/enemies/tests/`.

## Adding a theme or arena look

Themes are drawn in `tools/art/arenas.py` (palettes + shared atlas painter)
and the painter package `tools/art/themes/`: `classic.py` (Mossy Ruins, Sky
Citadel), `extra.py` (Crystal Caverns, Ember Keep, Frozen Spire), `more.py`
(Sunken Galleon, Clockwork Foundry, Thornwood Canopy, Neon Rooftops, Desert
Caravan), `bistro.py` + `bistro_bg.py` (Mosslight Bistro, Hearthspice Kitchen,
Moonpetal Patisserie) and `sun.py` (Sun Temple): each a 4 × 5 autotile atlas
plus a painted 640 × 360 backdrop, described in
`tools/authoring/author-specs.gd` (`ThemeDef`: accent color, category folder
and theme resource). Theme art lives under
`modules/arenas/themes/<group>/<name>/` (`classic`, `kitchen` or `sun`).
`TileTheme` lives in `core/art/tile-theme.gd`. Mossy
Ruins is the reference standard: layered pixel backdrop with lit windows,
banners, light shafts, glowing mushrooms and fireflies; weathered tiles with
moss caps, cast shadows and flowers; carved stone glyph decor (Mossy Ruins
only — the other themes keep their original decor tiles); plus the
`ArenaView` lighting passes (lanterns under ceilings, multiply shade with
moon and lantern pools, additive glow, screen-space vignette) and drifting
motes. Never add large single-image backgrounds; compose scenes from
tilemaps and small atlas sprites. The shared 12-avatar **Go Crew** sheet is
generated by the `tools/art/crew/` package (`paint.py` helpers, `roster_a.py`
and `roster_b.py` avatars, `sheets.py` poses); its art rules are in
`docs/franchise-plan.md` section 7. Monsters, balls and FX live in
`tools/art/sprites.py`. The
generator is idempotent and byte-compares before writing: rebuild only the
area you touched (`python tools/generate-assets.py themes=mossy-ruins sprites`,
needs ffmpeg for OGG clips), then import, then authoring. The campaign
world map follows the same rule: `tools/art/worldmap/` writes themed tile,
prop and landmark spritesheets plus the editable
`modules/campaign/data/world-map-layout.json` (40 × 80 grid: `1`–`9`, `A`
biomes, `.` sea, `anchors` tile pairs); `WorldMap` draws it with three
`TileMapLayer`s (`Water`, `Ground`, `Decor`) built by `WorldMapTerrain`.
Move tiles or landmarks in `grid` / `anchors` and run `python
tools/generate-assets.py map` (it rebuilds `water`, `ground`, `decor` and
`anchors_px`); `WorldMap` reads the landmark pixels straight from `anchors_px`
(`WorldMap.anchor_for(index)`), with no hard-coded list, so editing `anchors_px`
directly also moves sprites, plates, routes, click targets and the camera.
Both `anchors` tiles and the `anchors_px` pixels that the game reads are in
the same JSON.

## Capturing stills, clips and bot tours

- `bash tools/dev/capture.sh still <name> scene=campaign|arcade|lab|versus|teamshot key=value...`
  saves 1280×720 PNG stills straight from the real game window. Any other
  `GameStage` scene works with a direct path (`scene=res://modules/foodball/foodball.tscn`).
- `bash tools/dev/capture.sh clip <name> ...` records Movie Maker frames and
  encodes a short H.264 MP4 clip with ffmpeg.
- Keys: `start=0|1`, `bot=0|1`, `assist=0|1`, `cheat=0|1`, `map=1|2`,
  `arena=0|1` (arcade and teamshot: force the arena index; 0 = Sunny Yard, 1 = Bumper Loft),
  `ruleset=<res://...tres>` (teamshot: play this TeamshotRuleset instead of the
  game's default; e.g. Foodball's Pass Play ruleset),
  `kitchen=N` (a mode with a `start_kitchen_index` property, e.g. Foodball,
  opens that kitchen index first),
  `settings=1` (open the settings panel), `aimpose=1`, `aim=<seconds>`,
  `level=0..9`, `mode=0..2`, `unlock=1`,
  `players=1|2`, `seconds`, `boot`, `stills=t1,t2`, `seed=N`, `tour=0|1`,
  `stop_on_win=0|1`, `debug=0|1`, `tuning=1|bottom`, `hires=1|0` (1920 × 1080
  stills), `replay=record|<name|path>` (record or replay a `.replay` tape),
  `gif=1|0`, `webm=1|0` (export the captured run), `out=<folder>`. `map=1`
  opens the world map (2 unlocks every landmark); `aimpose=1` poses player 1
  while holding a throw (with `aim=<seconds>` as the sim time between ticks).
- `tools/dev/bot-pilot.gd` is the demo bot. It feeds `PlayerIntent` through
  `InputHub.debug_set_intent_override`, so it uses the same path as a device.
  It fetches the ball, carries it toward the nearest goal and kicks or throws
  it, hops over ledges and spikes, and follows a BFS route over the arena's
  wrapping 2 × 2 air graph (`tools/dev/bot-nav.gd`) to reach targets on other
  tiers. It never moves the ball or removes monsters. `assist=1` (off by
  default) only keeps players invulnerable, so a tour can still finish a hard
  level (`stop_on_win=1` ends on the win panel; `tour=1` keeps going through
  results). `cheat=1` (off by default) teleports a player stuck for 1.2 s to
  the next route waypoint, so a capture never stalls on a hard jump. For clean
  recordings keep `assist=0` and `cheat=0` so hits, respawns and lives are
  real.
- **Media rule:** every major part of the work leaves a still or a short clip
  of its most important or changed moment in `docs/media/` (folders: `campaign/`,
  `arcade/`, `lab/`, `versus/`, `clips/`, `marketing/`). Keep each folder at 10
  entries or fewer. For a release or big visual milestone run
  `python tools/dev/marketing.py` to refresh the whole marketing kit under
  `docs/media/marketing/` (stills, clips, showcase + vertical/square cuts,
  Steam capsules/key art in `capsules/`, store text in `store/`, captioned
  README; see `docs/marketing.md`).
- **Devlog rule:** each working day adds a dated entry under `devlog/`
  (`devlog/YYYY-MM-DD-<slug>/`) with `notes.md` and the best work-in-progress
  stills and one short clip; `devlog/README.md` is the index. Keep each folder
  at 10 entries or fewer and the root at 10 entries or fewer.

## Definition of done

- `bash tools/check.sh full` passes (import, authoring, `lint-structure.py`,
  the full headless suite with 0 failures). Use `check.sh fast` while
  iterating; it runs lint plus the arena, stage and campaign rule tests.
- `--import` and a headless boot of the changed scenes show no script errors.
- For UI, art or feedback changes: look at real frames. Headless tests do not
  show pixels. Capture stills (or a short clip) with `tools/dev/capture.sh`,
  view them, and keep the best one for the change under `docs/media/<area>/`.
- The handoff note names what was checked and what was not (for example
  physical gamepads).

## Git hygiene

- Do not commit `engines/`, `.godot/`, `__pycache__/` / `*.pyc`, temporary
  capture files or test progress files.
- Generated `.tres`, `.png` and `.ogg` files *are* committed, because they are
  the game's content and the editor or an exported build loads them directly.
- The asset generator never rewrites a file whose bytes did not change (PNG
  writers byte-compare, OGG encoding is deterministic and written only on a
  real change), so running it on a clean tree leaves `git status` clean. Never
  force a full re-export; pass only the changed areas.
- Tests may use classes from any module (the boundary lint exempts files under
  `tests/`); production code keeps the strict allow-list.
- Commit in small, focused batches with a short sentence that says why. Do not
  add AI or bot attribution footers to commits.
- Demo media in `docs/media/` is committed on purpose: it is the visual record
  of the build. Keep it small (stills and short clips).
