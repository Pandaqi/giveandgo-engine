# Engine architecture

This repository is the shared **giveandgo-engine** engine. Games use it as a
git submodule at their root (`giveandgo-engine/`) and call it at
`res://giveandgo-engine/...`; nothing is copied or synced. Kickback! and
Foodball are the two games built on it, and each keeps its own mode modules,
data, art and docs in its own repo:

- Kickback! game modules (campaign, arcade, lab), data, themes and pipeline:
  `kickback/docs/architecture.md`.
- Foodball game module, recipes, kitchens and pipeline: `foodball/docs/foodball.md`.

Everything below describes only the shared engine. All are Godot 4.8 projects
built on one idea: **content and numbers are data resources; scripts are small
services with one job each**. Scenes are thin; almost everything is built in
code from `.tres` data.

## Layers and modules

```
core/       math · input · tuning · fx (camera, hit-stop, replay, gif/webm export, pixel outline) · audio · ui · debug · art · settings · testing
              │ (no module references at all)
arenas      tile grid, tile mover, arena spec/view, reference theme (Duel Court)
balls       Ball + BallSpec + visuals + tile physics on the arena grid (reference ball specs, standard + boomerang behavior)
goals       Goal + GoalSpec + placement
players     Player + PlayerBallPlay + visuals (18-frame Go Crew sheet, costume overrides, team patterns, shared outline), driven by PlayerIntent
enemies     Enemy + EnemySpec + behaviors (slime, bat, shellback, spitter, ...) + shots
stage       GameStage + StageContacts + FeedbackDirector + GameChrome + extras/ (ThreatSweep, LivesLedger, Scoreboard, SpawnPortal, StageDebug)
lobby       MainMenu + LoginScreen + LobbySession + session/ (ModeCatalog, ModeDef, TeamshotWeekly, TeamshotLeaderboard) + Versus + Teamshot
```

Game modules live in the games: Kickback! adds `campaign`, `arcade` and `lab`
(see `kickback/docs/architecture.md`); Foodball adds `modules/foodball`.

The dependency law lives in `tools/lint-structure.py` as an allow-list:

| Module | May use |
| --- | --- |
| core | nothing from `modules/`; no `res://modules/` path |
| arenas | core |
| balls, goals | core, arenas |
| players, enemies | core, arenas, balls |
| stage | core + all actor/world modules |
| lobby | core + stage + actors (menu, shared login, versus, teamshot, catalog, weekly) |

A game declares its own modules in `tools/framework.json` or
`tools/authoring/framework.json` (Kickback!: `campaign`, `arcade`, `lab`;
Foodball: `foodball`). The mode modules are siblings: they never use each
other's classes. They only reference each other's scene paths for guarded
navigation (`nav_paths` in the lint), so any mode plus `core/` can be packed
as its own `.pck`. The one shared shell above the stage is `modules/lobby/`
(main menu, the one login screen, versus and teamshot); game modes use its
classes and navigate to its main menu scene. Shared pieces live below them:
`ResultsPanel` in `core/ui/` and `StageLayout` in `modules/stage/`. How to
build the next game on this engine is in [series-kit.md](series-kit.md).

## Shared world: GameStage

`GameStage` is a `Node2D` that every mode instantiates. It owns:

- `ArenaView`, `ArenaGrid` and `ArenaSpec` (tile arena, 32 × 18 tiles of
  32 px = 1024 × 576; `CameraRig` zoom 1.25 fills the 1280 × 720 screen and
  the   default view center is 512, 288). `GameSizes` (`core/tuning/game-sizes.gd`)
  is the single source of sizes: tile 32, ball radius 16, default compact
  player body 28 × 28 (~1 tile), enemy max 40 × 36, two-tile gates,
  three-tile tiers and 80 px gate clearance. Every player draws the shared
  12-avatar **Go Crew** sheet (`tools/art/crew/`: 18 frames of 44 px per
  avatar, docs/franchise-plan.md section 7); `PlayerVisuals` scales the sheet
  to any `body_size`, applies a costume override (`set_costume`) and the team
  colour + colour-blind pattern, and `BallVisuals` scales the ball sprite with
  its radius.
  Wrapping arenas (Kickback!'s campaign and lab, Foodball kitchens) wrap on
  both axes through 1–3 **edge gaps** per axis (one is the standard, three the
  maximum): each gap is a 2–4 tile opening on both opposite edges with the
  corners walled, one tile of air behind it and a depth of at most
  `MAX_GAP_DEPTH` (3) tiles — the distance from **both** wrapped-in edges
  until a 2 × 2 body can turn out of the lane (`ArenaSpec.wrap_horizontal`
  and `wrap_vertical`); closed arenas (Duel Court) are boxes with no gaps. `ArenaRules` (`modules/arenas/arena-rules.gd`) is the
  single gate: edge gaps (1–3 per axis, size, corners, stray openings, gap
  depth), mirror symmetry for arenas marked `mirrored`, open ratio (38–78 %,
  `tight` arenas at most 62 %), a 2 × 2 air clearance graph over wrapping
  neighbours and placement gates on wrapping arenas (bouncy pads need 5 tiles
  of headroom, permanent spikes leave 2 tiles above them and sit 2+ tiles
  Chebyshev from every player spawn, at most 8 permanent spikes).
  `ArenaOpenness` (`modules/arenas/arena-openness.gd`) is the comfort gate
  on top: the largest all-empty square may be 5 × 5 at most, and from every
  standing spot 32 rays and far targets must meet the thresholds listed in
  the readme (`report`, `problems`, `summary_line`; quick tool
  `tools/dev/arena-report.gd`, fast draft checker `tools/dev/arena-draft.gd`;
  `tools/authoring/arena-gates.gd` is the one gate set shared by authoring,
  report and draft tool). `TileKind`
  is the typed cell enum (EMPTY, SOLID, BOUNCY, SPIKE, TIMED_SPIKE `T`);
  `ArenaGrid` resolves timed spikes with its shared clock (`time`, `advance`,
  `cell_kind`, `raw_kind`, `timed_extended`, `timed_glowing`, `timed_warning`,
  `ArenaSpec.timed_spike_period` 3.6 s and `timed_spike_on_time` 1.8 s);
  `ArenaView` draws the slot, warning glow and extended spikes from the phase
  the grid hands to `set_timed_phase`. It also owns the lighting: up to four
  seeded pixel lanterns under ceilings (`_seed_lanterns`), a multiply shade
  pass and an additive glow pass over the static arena (inline shaders,
  ambient night + moon pool + warm lantern pools with flicker) and a
  screen-space vignette CanvasLayer below the HUD. `GoalSpec.radius` is 16 (one tile) and `shape` picks a
  circle or a square gate; authoring rejects gates that are not cell-aligned.
  Authoring prints the summary per arena. `tools/authoring/map-builder.gd`
  builds a spec from a half map (`filled_half` + `erase`) and mirrors it
  (`mirror`); the engine's `tools/authoring/author-arenas.gd` authors Duel
  Court, and each game authors its own arenas in its own `tools/authoring/`
  (Kickback!: `arena-campaign.gd` + `author-arenas.gd`; Foodball:
  `author-foodball.gd`).
- `CameraRig`, `HitStop`, `AudioDirector`, `InputHub`, `DebugShapes`.
- `FeedbackDirector` (sound, particles, shake, popups; reads `FeedbackTune`;
  `popups_enabled`, `set_player_count`, `crowd_shake_scale`; no number
  popups: labels only).
- Joined `players`, live `balls`, `enemies`, `shots` and `goals`.
- Pending timers (`schedule(delay, callable)`), RNG seeding and debug text.

Contacts, boons, wrapping and stomps live in `StageContacts`
(`resolve_stomp_contacts`: a falling player whose feet land on a monster's
head plane — within `PlayerTune.stomp_feet_above` 18 px above to
`stomp_feet_below` 14 px below the top edge, with no minimum horizontal
overlap (`stomp_min_x_overlap` 0) — defeats it and bounces up only while the player
holds a ball, and never drops that ball; any other contact, including
falling onto a flank, hurts through `ThreatSweep`;   `PlayerTune` Stomp group; `PlayerTempo` in `modules/players/player-tempo.gd`
  holds the tempo-skill timers: a dash-catch in the final
  `perfect_catch_fraction` (0.35) of `dash_catch_grace` arms a faster next
  throw (`perfect_throw_speed_scale` 1.2 for `perfect_catch_window` 1.5 s); a
  fast free ball (`volley_min_speed` 420) touched while dashing or airborne
  is volleyed off the body with `volley_boost` 1.15 without being caught; a
  registered pass reception refills the receiver's dash and air dash and arms
  `pass_throw_speed_scale` 1.15 for `pass_throw_window` 1.5 s; failed GRAB
  presses and empty-handed THROW presses are buffered for `throw_buffer_time`
  0.12 s and fire when a catch becomes possible (`PlayerBallPlay`));
debug bindings and text live in `StageDebug`. `TileMover.move` depenetrates a
body that starts inside a wall before it moves (`_depenetrate_info`, shortest
path including spikes when `spikes_block` is on), cancels velocity into that
tile and reports `hit_x` / `hit_y`, so squeezed bodies never tunnel or wrap;
ball body bounces and deflections depenetrate the same way. Players pass
`spikes_block = true`, so spikes from the side act as a solid wall and wrap
lanes treat them as filled; landing on top still hurts. `ThreatSweep` tests
the player's hurt box (`Player.hurt_half_extents()`, 4 px inset per side from
`PlayerTune.hurt_inset`), probes 4 px below the visual feet for spikes
(`touches_spikes`) and gives monster contact 2 px of slack. Monster hit boxes
add `EnemyTune.hit_bonus` (5 px) to ball reach and stomp x-overlap in
`StageContacts`. Ball-enemy contacts sweep the relative motion
(`ball_move - enemy_move`), so hits use closing speed; `Enemy.take_hit` takes
the closing speed and `hit_velocity` and `_try_nudge` pushes along the hit
velocity. Every wrap, teleport, carry, catch and release runs
`WrapSnap.reset(node)` (`core/fx/wrap-snap.gd`) to reset physics interpolation
on the wrapped subtree, so sprites never smear across the seam.
`resolve_enemy_hazards` defeats a staggered monster that touches spikes
(`defeat_source = &"spikes"`, credited to `last_nudge_slot`) and passes a
shove from one staggered monster to another (`Enemy.apply_nudge`); a
staggering monster ignores spike blocking in `Enemy.move_grounded` so a shove
can carry it onto the spikes (walking monsters still turn at them).
`update_targets` keeps only points some living player can see in a straight
line (`_aim_target_visible`), so aim assist never bends a throw into a wall.
`PlayerBallPlay` holds body kicks, the swept dash-catch (plus
`PlayerTune.dash_catch_grace` after a dash), grab and the hold-to-aim throw;
`AimMath` resolves the 360° aim from pointer, right stick, move keys (while
throw is held) or the last aim, and `PlayerAimIndicator` draws the pixel aim
arrow. A dash-catch latches: `on_dash_started` sets `_throw_needs_release`
for a dash started empty-handed, so releasing DASH never throws the ball it
caught; the player lets go and presses again to aim. `AimAssist`
(`core/math/aim-assist.gd`) bends the throw toward the nearest target in a
cone while aiming (`adjust`: 260 px, 14°, pull 0.8) and tightens to a 6° snap
on release (`release_adjust`); `PlayerBallPlay.assisted` applies it and
`GameStage.current_aim_assist()` sets `player.aim_assist` on every input poll
from `stage.aim_assist_override` and the Settings switch. `PlayerRespawn` holds the respawn/downed flow and the player stat flags
(`did_move`, `did_jump`, `did_dash`, `did_catch`, `did_aim`, `did_throw`,
`did_stomp`, …) the tutorial reads. `StageLoadout` owns ball loadout logic:
one ball per joined player, cycling the layout's loadout over the seats, and
adding a ball when a player joins mid-run. `GameStage` stays a coordinator.

Physics runs at 120 physics ticks per second with physics interpolation on
(`project.godot`), and fast movers are swept: `Ball`, `EnemyShot` and the
player catch carry a `previous_position`, and `SegmentMath` does wrap-aware
segment tests (`grid.nearest_delta`) so a fast ball or dash cannot tunnel
through a target or seam. `Ball` contacts in `StageContacts` are swept the
same way; the ball trail in `BallVisuals` is split into pieces at wrap seams.

Input: `InputCatalog` ships every device family in three `button_setup`
variants (2: JUMP + DASH/THROW, 3: separate THROW/GRAB, 4: separate GRAB and
THROW). `InputHub.configure(catalog, max, button_setup)` and
`set_button_setup(value)` swap joined slots silently; `PlayerIntent` carries
`move_y`, `aim_x/aim_y` (right stick), `throw_*`, `grab_*`, `dash_is_throw`.
`InputHub.set_joining_enabled(value)` gates hot-join and
`set_leaving_enabled(value)` gates every in-play seat change: `leave_slot`
refuses while it is off and an unplugged gamepad keeps its seat
(`unassigned_schemes()` stays empty while joining is off; `debug_join` bypasses
the gate for tests). `GameChrome.apply_match_rules(stage, playing)` sets both
gates (seats open while not playing or while Join / leave mid-game is on),
offers one "Leave as P#" pause-menu entry per joined player (`PauseMenu.
set_leave_slots`, `leave_requested(slot)` → `InputHub.leave_slot`), turns aim
assist off with the settings switch, applies `screen_shake` and sets
`feedback.popups_enabled` from `show_feedback_text`. Slots always compact to the first free ones: a leave or
a lower limit emits `player_left` / `player_moved(higher, higher - 1,
scheme)`, and `StageContacts.hub_moved` moves the Player node to its new slot
while it keeps position, held ball and state.
`DeviceReader` maps schemes to raw device state; `PlayerBallPlay` decides what
the buttons mean for the current intent.

Signals a mode can rely on: `player_joined/left`, `ball_spawned/removed`,
`ball_ground_touched`, `enemy_defeated/damaged/deflected`, `enemy_shot_fired`,
`goal_triggered`, `boon_granted`.

## Modes

### Lobby and Versus (`modules/lobby`)

The game's main scene is `res://giveandgo-engine/modules/lobby/main-menu.tscn`.
`MainMenu` lists the modes of the game's `ModeCatalog` (Kickback!: Campaign,
Versus, Target Rush, Teamshot, Teamshot of the Week, Comeback!, Physics Lab;
Foodball: Foodball, Pass Play, Pass Play of the Week), then an optional
sandbox scene (`[giveandgo] lab_scene`), Settings and Quit; the menu title,
subtitle and sticker text also come from the catalog.
Play modes go to `LoginScreen` (`login.tscn`), the one login screen of the game:
players join, pick fighter and colour, ready up (empty seats show real join
keys from `InputHub.join_key_labels`), and ESC returns to the menu. Starting
writes a `LobbySession` (`lobby-session.gd`) holding the chosen mode, joined
schemes, button setup, player limit and a `PlayerPicks` snapshot; the mode
scene restores it with `LobbySession.apply_to(hub, picks)`. A sandbox scene opened from the menu
(`[giveandgo] lab_scene`) clears the session first.

`VersusDirector` + `VersusRules` + `VersusHud` run the competitive mode on
the authored Duel Court arena (`modules/lobby/versus/duel-court/arena.tres`): 2+ players,
3 lives each, a fast ball hit costs a life and scores the attacker a hit
point (spikes cost a life, no point), hit cooldown 0.4 s, respawn delay
1.2 s and invulnerability 1.6 s; the last duelist standing wins. The HUD
shows one card per duelist with lives and hits; results offer REMATCH and
MAIN MENU.

### Teamshot (`modules/lobby/teamshot`)

The shared co-op score-attack mode, owned by the framework and proven first
in Kickback!. `TeamshotDirector` restores the login seats like Versus, then loads the game's
`TeamshotRuleset` data (arenas, ball specs, enemy specs — the engine ships
none; Kickback! authors `kickback/data/teamshot.tres`, Foodball authors
`modules/foodball/data/teamshot.tres`), picks an arena at random (never the
same one twice), and streams monsters until the clock or the shared life
pool runs out. `TeamshotRules`
holds the pure rules (one team score, shared lives, pass chain, per-player
points and passes, ranks); `TeamshotSetup`, `TeamshotHazards` and
`TeamshotFeedback` keep the director small; `TeamshotHud` shows TIME, TEAM
SCORE, TEAM LIVES pips, PASS CHAIN, per-player portraits and points, and a
hint bar. `TeamshotTune` is appended to the profile through
`TuningProfile.extra_sections` (clock 120 s, 5 shared lives, spawn pacing
2.2 s → 0.7 s, up to 6 monsters, pass window 3 s, max ×6, base 25, life
bonus 150, ranks S 5000 / A 3000 / B 1500). The director ticks the pass
chain on real teammate touches and cashes it in on a monster defeat; a
downed player pops back at the next beat; results show score, rank and
contributions. A game ships Teamshot by authoring its own ruleset resource
in its own `tools/authoring/` (Kickback!: `tools/authoring/author-modes.gd`,
`kickback/data/teamshot.tres`; Foodball: `author-foodball.gd`,
`modules/foodball/data/teamshot.tres`). Tests:
`modules/lobby/tests/test_teamshot.gd`. A game can ship extra rulesets the
same way (for example Kickback!'s comeback ruleset,
`kickback/data/comeback.tres`). A catalog row with
`weekly = true` opens the seeded weekly mode (`tests/test_weekly.gd`).

### Shared series layer: catalog, weekly, replay, accessibility

- **Mode catalog (`modules/lobby/session/`).** `ModeCatalog` (`mode-catalog.gd`)
  loads the resource named by the `giveandgo/mode_catalog` project setting.
  Each `ModeDef` row holds id, title, menu label, note, subtitle, ready text,
  scene, minimum players, optional `ruleset_path`, `weekly` flag and order.
  The catalog also carries `game_title`, `game_subtitle` and `sticker_text`.
  `MainMenu` and `LoginScreen` read it, so a game adds modes by authoring its
  catalog, not by editing menu tables. Kickback! ships
  `kickback/data/modes.tres`; Foodball ships `modules/foodball/data/modes.tres`.
- **Teamshot of the week.** `TeamshotWeekly` computes the ISO week label, the
  weekly seed and the ruleset hash (`week_info`, `weekly_seed`, `weekly_card`),
  records finished weekly rounds and explains placement in the results panel.
  `TeamshotLeaderboard` stores local best runs per week and ruleset hash in
  `user://`. A catalog row with `weekly = true` opens the shared Teamshot
  scene in seeded weekly mode.
- **Replay (`core/fx/replay.gd`, `replay-export.gd`).** `Replay.Recorder`
  packs each physics tick's `PlayerIntent` rows for the joined seats plus the
  seat snapshot and seed into a `.replay` JSON tape. `Replay.Pilot` feeds the
  tape back through `InputHub.debug_set_intent_override`, so modes see the
  same input as a device. Modes that use randomness read `stage.rng`, so
  `Replay.apply_seed` reproduces a run. `ReplayExport` turns captured PNG
  frames into GIF and/or WebM with ffmpeg (capture keys `gif=`, `webm=`).
- **Accessibility (`core/settings/game-settings.gd`, settings panel).**
  Screen shake (`screen_shake`), flash strength (`flash_intensity`),
  colour-blind team patterns (`team_pattern`: stripes, chevrons), large text
  (`large_text`, applied through `UiKit.text_scale`), toggle aim
  (`toggle_aim`), swapped gamepad jump/dash buttons (`pad_swap`), control
  hints, feedback text, FLOW meter, aim assist and mid-game join.
  `GameChrome.apply_match_rules` applies them to the stage, HUD and input as
  settings or mode change. Tests: `core/settings/tests/test_settings.gd`.
- **Stage hooks (`modules/stage/`).** `stage.add_zone(id, at, radius)` emits
  `zone_reached(id, ball, position)` when a ball enters the zone
  (`set_zone_enabled` turns it on or off); `stage.spawn_item(spec, at,
  velocity)` drops a ball from data; `stage.set_crew_costume(costume)`
  overrides the whole crew's sheet; `ArenaSpec.markers` carries named point
  groups that `ArenaScale` moves when an arena grows. `modules/stage/extras/` holds
  `ThreatSweep`, `LivesLedger`, `Scoreboard`, `SpawnPortal` and `StageDebug`
  for every mode (campaign and Foodball both use the sweep and the ledger).

## Tuning and specs

- `TuningProfile` has seven built-in sections: `PlayerTune`, `BallTune`,
  `TargetTune`, `RoundTune`, `EnemyTune`, `FeedbackTune`, `UiTune`, plus
  `extra_sections`: any `Resource` a gameplay module appends to ship its own
  live-tunable numbers without editing the profile, the panel or the store.
  Every gameplay and feel
  number is an `@export`; `ensure_valid()` clamps values. That includes all
  feedback numbers: particle lifetimes and speeds, ring sizes, popup colours
  and offsets, hit-stop and shake scales, and celebration confetti
  (`FeedbackTune`), absorb invulnerability (`PlayerTune`), join grace, hot
  chain threshold and victory delay (`RoundTune`), and the sandbox spawn gap
  (`EnemyTune`). The engine's reference profile
  `core/tuning/data/default.tres` stores only overrides; the script defaults
  in `core/tuning/sections/*.gd` are the source of truth, and presets store
  their differences. Each game ships its own profile (Kickback!:
  `kickback/data/kickback-default.tres`; Foodball:
  `modules/foodball/data/foodball-default.tres`) selected by `[giveandgo]
  default_profile`.
- Shipped presets: `snappy`, `cozy` and `classic` under
  `core/tuning/data/presets/`. `classic` disables double jump (`air_jumps = 0`),
  wall cling and air dash — the old prototype movement.
- `TuningPanel` edits any exported value live and saves presets to
  `user://tuning-presets/`.
- Gameplay content is data too: `BallSpec` (match, heavy, blaze), `EnemySpec`
  (slime, bat, shellback, spitter, grub, mole, crow, wisp, pod), `GoalSpec` (speed, ward, extra ball),
  `ModeSpec` (easy, hardcore, pro; `aim_assist` 1.0 / 0.4 / 0.0). New monster types mostly mean a new
  `EnemySpec` + behavior script; numbers stay in the resource.
- `EnemyTune` Nudging (`nudge_mode`, `nudge_push`, `nudge_speed_transfer`,
  `nudge_upward`, `nudge_stun`, `nudge_friction`, `nudge_max_speed`,
  `nudge_chain_bumps`, `nudge_chain_retain`, `nudge_spikes_kill`,
  `spike_kill_score_scale`) drives how hits move monsters instead of killing
  them; `EnemySpec.nudge_scale` and `BallSpec.nudge_multiplier` set the mass
  per monster and ball.
- Ball behaviour is pluggable: `BallSpec.behavior` picks a `BallBehavior`
  (`standard` or `boomerang`, created by `BallBehaviors.create`). A boomerang
  throw flies for `BallSpec.return_delay`, then homes back to its thrower with
  `return_accel`, passes back through the owner's body, and can be caught or
  re-kicked. A new flight rule is one script in `modules/balls/behaviors/` plus
  a match arm; a new ball type is just another `BallSpec`.

## Rendering, art and sound

- `ArenaView` bakes the tile grid into one texture and draws it as wrapped
  copies. The look is layered from small tiles, never one big image: a
  640 × 360 painted backdrop (stretched to 1024 × 576), the autotile layer
  from a 128 × 160 atlas, optional decor tiles over interior blocks (each
  theme chooses its own), deterministic per cell, and animated
  accent-coloured fireflies on top. Atlas order: indices 0–15 autotiles by
  4-neighbour mask (N=1, E=2, S=4, W=8), 16 bouncy pad, 17 spikes, 18–19 decor.
- The engine paints its reference theme (`modules/arenas/themes/reference/duel-court`,
  authored by `tools/authoring/author-arenas.gd`) with the generic theme
  builder: `tools/art/arenas.py` holds `register(name, theme, solid_tile,
  background, group, decor)` and `write_all(root, base_dir, names)`;
  `tools/art/theme_kit.py` holds the shared backdrop, sparkle and edge
  helpers. Each game registers its own themes and writes them into its own
  folders with its own `tools/generate-assets.py` (Kickback!: 11 arena themes
  under `kickback/data/themes/` and the tiled campaign world map in
  `kickback/tools/art/worldmap/`; Foodball: 3 bistro kitchens under
  `foodball/modules/foodball/themes/`). `TileTheme` lives in
  `core/art/tile-theme.gd`.
- All PNG images and OGG sound clips are produced by Python generators that
  use only the standard library (`tools/generate-assets.py` for engine art:
  sprites, reference theme, UI kit and 27 audio clips; OGG encoding calls
  `ffmpeg`), plus each game's own `tools/generate-assets.py`. Raw WAV files
  are never kept in a project.
- Players draw the shared full-colour Go Crew sheet (`tools/art/crew/`) and
  the shared pixel-outline shader (`core/fx/outline.gdshader` +
  `PixelOutline`, `core/fx/pixel-outline.gd`, with a cached material per
  width/colour/halo). In cloth-tint mode it recolours only neutral grey
  pixels (team-colour cloth) with the player colour, keeps ink and each
  avatar's own colours, adds the colour-blind team pattern and draws a hard
  dark outline plus a player-coloured halo. `PlayerPortrait` applies the same
  tint rule at runtime for UI portraits. Other actors use `PixelOutline` too
  (balls and Foodball dishes, monsters, kitchens' stations, customers and
  order icons), so every important element has a crisp hard edge. Other
  actors tint shared greyscale sprites with colors from their spec or tune,
  so palettes are data.

## Content pipeline

```
engine: tools/art/*.py + tools/art/audio.py
        │  python giveandgo-engine/tools/generate-assets.py
        ▼
giveandgo-engine PNG / OGG files ──► godot --import ──► .import sidecars
        │
giveandgo-engine/tools/authoring/*.gd ──► author-resources.gd -- --engine
        ▼
core/tuning/data/*.tres · core/input/data/input-catalog.tres
modules/balls/specs/*.tres · modules/enemies/specs/*.tres · modules/goals/specs/*.tres
modules/lobby/versus/duel-court/arena.tres · modules/arenas/themes/reference/*
```

Games run their own generator and their own `tools/authoring/author-entry.gd`
through `res://giveandgo-engine/tools/author-resources.gd`; their data lives
in their own repo (`kickback/data/`, `kickback/modules/*/`, or
`foodball/modules/foodball/{data,themes}/`). A game run never rewrites engine
files.

Never edit generated `.tres`, `.png` or `.ogg` files by hand; change the
generator and re-run. Saved resources reference children as external `.tres`
files so each level, wave and spec can be opened and packed on its own.

## Size and structure limits

`tools/lint-structure.py` fails when:

1. a `.gd` or `.py` file under `core/`, `modules/`, `tools/`, `docs/` or
   `skills/` has more than 500 lines;
2. a folder anywhere under the project root or those roots holds more than 10
   entries (dotfiles, `.import` and `.uid` sidecars do not count);
3. a module uses a class or `res://modules/<name>/` path outside its
   allow-list (string literals and comments are ignored for class names).
   Modes may add each other's scene paths through `NAV_PATHS` for guarded
   navigation only; classes never cross between modes.

Engine helpers exist for this reason: `player-ball-play.gd`,
`player-aim-indicator.gd`, `stage-contacts.gd`, `stage-debug.gd`,
`stage-loadout.gd`, `player-respawn.gd`, `scoreboard.gd`, `threat-sweep.gd`,
`player-picks.gd`, `player-login.gd`, `key-hint.gd`, `player-tempo.gd`,
`ui-theme.gd`, `pixel-outline.gd`, `menu-keys.gd`, `stage-layout.gd`,
`arena-rules.gd`, `results-panel.gd`, `aim-assist.gd`, `game-settings.gd`,
`settings-panel.gd`, `pause-menu.gd`, `pop-style.gd`, `arena-scale.gd`,
`enemy-stuck-probe.gd`, `lobby-session.gd`, `main-menu.gd`, `login-screen.gd`,
`versus-rules.gd`, `versus-director.gd`, `teamshot-director.gd`. Each game
splits its own large modes into helpers the same way (for example Kickback!'s
campaign pipeline and Foodball's `foodball-kitchen.gd`).

## UI theme

One pixel theme for every screen: `UiTheme.build(ui)` (`core/ui/ui-theme.gd`)
builds a Godot `Theme` from the bundled Pixeloid fonts in `core/ui/fonts/`
(bold for buttons and headings, body for text, mono for the smallest
labels of 12 px or less, antialiasing and hinting off) plus the shared
nine-patch styles, check-box icons, spin-box arrows, scrollbars, popup menus,
tooltips and line edits.

`UiKit` (`core/ui/ui-kit.gd`) is the only UI helper layer, and it carries the
look: every widget style is a `StyleBoxTexture` from `core/ui/art/`
(generated by `tools/art/uikit.py` with palette-tinted copies):

- `panel_style` — the dark backing frame with a tinted border (modal boards,
tuning panel and pause menu);
- `card_style(ui, tint, alpha, pad_h, pad_v)` — pixel card with a coloured top
  bar and corner brackets (login seats, mode tickets, settings board, join
  cards);
- `plate_style`, `ribbon_style` — map plates with end caps and ribbon tags
  (selected mode, cleared marker, result subtitle);
- `bubble_style` + `BUBBLE_TAIL_PATH` — speech bubble for tutorial hints;
- `button_box(state, ui, gold)` — chunky pixel buttons with a pressed offset,
  plus `style_button`, `style_menu_button`, `keycap_style`, `style_line_edit`,
  `style_option`, `style_check`, `style_bar` (track + fill for timers and the
  FLOW meter);
- `swatch_frame_style(ui, hot)` — the frame around colour pickers in the
  tuning panel (the picker button itself is flat, the frame carries the pixel
  border and highlights on hover);
- `texture(path)`, `tinted_texture(path, tint)`, `heading`, `caption`,
  `add_shadow`, `label`, `label_as` and `apply_theme`.

The design rule that goes with the kit: information sits directly on the
screen (with outline or drop shadow for readability) whenever it does not
need grouping. Boxes are kept for things that really group: cards, modal
boards, the pause menu, the tuning panel. `KeyHint` (`core/ui/key-hint.gd`)
renders a row of keycap panels + a one-word action; the login screen,
the games' tutorial and world-map hints and the menus all use it so on-screen explanations are
icon-first.

**Pass Ticket motif.** `PopStyle` (`core/ui/pop-style.gd`) carries the bold
series look shared by every game: finish-line bands (two checker rows fading
into dither, `core/ui/art/finish_band.png`, `add_finish_band` /
`add_finish_edges`) on screen edges, HUDs and the loading transition; the
bottle-cap ball seal behind titles (`core/ui/art/burst.png`); the
twin-chevron pass mark (`core/ui/art/icons/pass_loop.png`,
`PopStyle.add_pass_loop`); level ribbon stickers; a soft halftone backdrop;
and a loading scene with ink cover, finish bands and the mark
(`PopStyle.change_scene`). Main menu, shared login, pause menu, results
panel and the HUDs call it; `tools/art/arenas.py` paints the same checker/
dither top on every bouncy pad atlas tile, and `tools/art/uikit.py` with
`tools/art/uikit_marks.py` generates the seal, pass mark and finish-band
textures. Nothing in the motif is rotated.

**Engine placement, pathing and player gating.** `modules/placement/` holds
`PlacementRule`, `PlacementSolver` and `PlacementSet` (constraints such as
needs floor/support/wall/ceiling/open, solving a position, and live move,
drag and change signals). `modules/pathing/` holds dynamic `PathGrid` +
`PathFollower` (jumps, hops, drops, retarget, pause, interrupt) and static
`PathRoute` + `RouteFollower`. `core/settings/player-gate.gd` (`PlayerGate`)
reads a feature's `min_players` so modes can turn a feature on only for the
current crew size. `Ball` tracks clean passes (`clean_pass_from`,
`clean_passes`, `pass_made`, `drop_pass()`): a pass counts only when the ball
travels from one player to another without resting or falling still.

Game UI art lives in each game (Kickback!'s mode icons and world-map art in
`kickback/modules/campaign/art/`, Foodball's dish/customer/station sheets in
`foodball/modules/foodball/art/`); the shared UI art, buttons and icons live
under `core/ui/art/`.

## Testing

- `core/testing/test-kit.gd` (`TestKit`) gives assertions, `track(node)` and
  `wait_physics(frames)`; `cleanup()` frees tracked nodes and resets time scale.
- `tools/run-tests.gd` is a `SceneTree` runner: it scans every `tests/` folder
  under `core/` and `modules/`, loads `test_*.gd`, runs each `test_*` method on
  a fresh instance, and exits non-zero on any failure or script that fails to
  load. Optional substring filters after `--` limit the run (a file runs when
  it matches any).
  Each game defines its own `tools/check.sh` (`fast` while iterating, `full`
  before hand-off: import, authoring, lint, warnings and every test of the
  engine plus that game).
  `test_arenas.gd` asserts the arena gates on Duel Court and every arena the
  game ships (it scans the game's `modules/`), plus accept/reject cases for
  gaps, gap depth and mirroring; `test_arena_gates.gd` covers the two-ended
  depth gate with asymmetric and mirrored rooms; `test_arena_view.gd` covers
  baking, decor, fireflies, lantern seeding and the light passes;
  `test_player_sizes.gd` covers the 12-avatar crew sheet, portrait tinting,
  the compact default, free sizes and one-tile gaps; `test_stage.gd`,
  `test_balls.gd`, `test_tile_mover_safety.gd` (start-inside-wall tunnels plus
  a seeded torus fuzz), `test_contacts_sweep.gd` (offset grid sweeps for every
  monster) and `test_settings.gd` cover stomp versus side contact, spikes
  (including on top of timed spikes), wall squeeze depenetration and the
  scrollable settings panel. `tools/check-warnings.py` compiles every script
  of the engine and the game and fails on any debugger warning or load error;
  it takes a lock file (`tools/dev/.warn-lock`) so two warning runs never
  patch `project.godot` at the same time, and `--only=<prefix>[,<prefix>]`
  limits it to some folders.
- Unit tests step actors by calling `_physics_process(dt)` directly for exact
  numbers. Integration tests add directors to the tree, join via
  `InputHub.debug_join(&"kb-left")`, and build tiny arenas in code.
  `core/audio/tests/test_audio.gd` asserts every `Sfx` name resolves to an
  imported OGG `AudioStream` and that `AudioDirector` loads all 27 clips.
  Each game keeps its own mode tests (Kickback!:
  `kickback/modules/{campaign,arcade,lab}/tests/`; Foodball:
  `foodball/modules/foodball/tests/`).

## Dev media and demo bots

`tools/dev/capture.sh` records stills (PNG saved straight from the viewport)
or short clips (Movie Maker frames encoded to MP4 with ffmpeg) of any mode at
a moving camera of your choice. Run it from the game root. The shared scene
keys are `scene=teamshot|versus|login|menu`; any other value is a
`res://...` scene path (the game's own modes). Keys include `players`,
`seconds`, `stills`, `out`, `seed` (repeatable runs), `tour` (press through
results), `stop_on_win` (end on the win panel), `settings=1` (open the
settings panel over the pause menu), `aimpose=1` (hold a ball and aim
up-right with P1), `ruleset=res://...tres` and `kitchen=N` (a mode with a
`start_kitchen_index` property, e.g. Foodball). A game can add scene keys in
`tools/dev/capture-scenes.json` and behaviour hooks in
`tools/dev/capture-game.gd` (`scenes()`, `after_boot(scene_key, root, args)`,
`advance_flow(...)`, `summary(root, scene_key)`, `goals(root, scene_key)`);
a game registers its own scenes and keys there (Kickback!: `start`, `level`,
`mode`, `unlock`, `map=1|2`, `sweep=1`, `debug=1`). The login still
joins demo seats on the login screen's own hub; menu and login are UI-only
scenes without a stage.

`tools/dev/bot-pilot.gd` (with the route planner in `tools/dev/bot-nav.gd`)
is a demo bot. It writes `PlayerIntent` objects for joined players through
`InputHub.debug_set_intent_override(slot, intent)` (the hub copies them into
the slot intent every poll, so bots use the same path as devices). It chases
goal points supplied by the capture driver (monsters, targets), runs into the
nearest free ball to kick it with its body or dashes through it to catch it,
carries it toward the goal and throws it with DASH. Its humanization adds
reaction gaps, a short hold after a dash-catch and an aim beat before each
throw. For targets on another tier it plans a BFS route over the same
wrapping 2 × 2 air graph the arena gate checks (`BotNav.route`), steers to
the next waypoint, and
falls back to the route whenever it gets stuck. It never moves the ball or
removes monsters. `assist=1` (off by default) only keeps players invulnerable,
so a tour can still reach later waves; `cheat=1` (off by default) teleports a
player stuck for 1.2 s to the next route waypoint.

`python giveandgo-engine/tools/dev/marketing.py` builds on these drivers to
record a game's marketing kit from its own `tools/dev/marketing-plan.json`: UI
and arena stills, gameplay clips, `showcase.mp4` plus blurred-background
vertical (1080 × 1920) and square (1080 × 1080) cuts, and a captioned README
under `docs/media/marketing/` (shared tool: `docs/marketing.md`). The
`capsules` group runs `tools/dev/steam-art.gd` for the Go Crew hero key art
and every Steam capsule size (plus library art, page background, logo and
client icon) and writes the store copy (`store/steam-page.md` + `.json`)
from the plan's `store` block; `--only store` rewrites only the store text.
`GameChrome.debug_visible()` gates debug text so shipped captures stay clean.
Stills and clips live in each game's `docs/media/`.

## Packaging note

Every module is a folder with its own scripts, data, art and tests, and the
mode modules never use each other's classes. Navigation between modes uses
`res://modules/<other>/<scene>.tscn` path strings guarded by
`ResourceLoader.exists`; the lint lists those edges in `NAV_PATHS`. Shared
pieces sit below the modes (`StageLayout` in `modules/stage/`, `ResultsPanel`
in `core/ui/`). A mode plus `core/` and its lower modules can therefore be
packed as its own `.pck`; leave out another mode folder and navigation to it
is skipped cleanly.
