# Architecture

This repository is the shared **giveandgo-engine** framework plus the
**Kickback!** reference game; the sibling project `foodball/` is the second
game (its own modules sit on the same shared files). Both are Godot 4.8
projects built on one idea: **content and numbers are data resources;
scripts are small services with one job each**. Scenes are thin; almost
everything is built in code from `.tres` data.

## Layers and modules

```
core/       math · input · tuning · fx (camera, hit-stop, replay, gif/webm export) · audio · ui · debug · art · settings · testing
              │ (no module references at all)
arenas      tile grid, tile mover, arena spec/view, themes (10 classic, 3 kitchen, Sun Temple)
balls       Ball + BallSpec + visuals + tile physics on the arena grid (dish and boomerang specs)
goals       Goal + GoalSpec + placement
players     Player + PlayerBallPlay + visuals (18-frame Go Crew sheet, costume overrides, team patterns), driven by PlayerIntent
enemies     Enemy + EnemySpec + behaviors (slime, bat, shellback, spitter, ...) + shots
stage       GameStage + StageContacts + FeedbackDirector + GameChrome + extras/ (ThreatSweep, LivesLedger, Scoreboard, SpawnPortal, StageDebug)
lobby       MainMenu + LoginScreen + LobbySession + session/ (ModeCatalog, ModeDef, TeamshotWeekly, TeamshotLeaderboard) + Versus + Teamshot
campaign    CampaignDirector + CampaignView + rules + specs + levels + UI
arcade      TargetRushDirector + ArcadeWorld + targets + HUD
lab         Lab sandbox on the shared stage
```

The dependency law lives in `tools/lint-structure.py` as an allow-list:

| Module | May use |
| --- | --- |
| core | nothing from `modules/`; no `res://modules/` path |
| arenas | core |
| balls, goals | core, arenas |
| players, enemies | core, arenas, balls |
| stage | core + all actor/world modules |
| lobby | core + stage + actors (menu, shared login, versus, teamshot, catalog, weekly) |
| campaign | core + stage + lobby + actors |
| arcade | core + stage + lobby + actors |
| lab | core + stage + actors |
| foodball (in the `foodball/` project) | stage + arenas + players + balls + enemies + goals + lobby |

The mode modules are siblings: they never use each other's classes. They
only reference each other's scene paths for guarded navigation (`NAV_PATHS`
in the lint), so any mode plus `core/` can be packed as its own `.pck`.
The one shared shell above the stage is `modules/lobby/` (main menu, the one
login screen and the versus mode); campaign and arcade use its classes, and
lab only navigates to its main menu scene. Shared pieces live below them:
`ResultsPanel` in `core/ui/` and `StageLayout`
in `modules/stage/` (the arena + ball loadout + gate placements that both a
`LevelSpec` and the lab stage use). Side modes linked from the world map are
data: `CampaignSpec.links` holds `ModeLink` resources (`title` + `scene_path`),
`WorldMap` emits `link_requested(scene_path)` and the director loads the
scene, so a new linked mode needs no world-map code. How to build the next
game on this framework is in [series-kit.md](series-kit.md).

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
  Campaign and lab arenas wrap on both axes through 1–3 **edge gaps** per axis
  (one is the standard, three the maximum): each gap is a 2–4 tile opening on
  both opposite edges with the corners walled, one tile of air behind it and a
  depth of at most `MAX_GAP_DEPTH` (3) tiles — the distance from **both**
  wrapped-in edges until a 2 × 2 body can turn out of the lane
  (`ArenaSpec.wrap_horizontal` and `wrap_vertical`); arcade arenas are closed
  boxes with no gaps. `ArenaRules` (`modules/arenas/arena-rules.gd`) is the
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
  Authoring prints the summary per arena. Campaign layouts are data in
  `tools/authoring/arena-campaign.gd` (one entry per level: 16-column ASCII
  half map, spawns, theme); `tools/authoring/map-builder.gd` builds the spec
  (`filled_half` + `erase`), mirrors the half (`mirror`) and is also used by
  `tools/authoring/author-arenas.gd` for the lab, Duel Court and arcade
  arenas.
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

`MainMenu` (`res://modules/lobby/main-menu.tscn`, the project's main scene)
lists the modes of the game's `ModeCatalog` (Kickback!: Campaign, Versus,
Target Rush, Teamshot, Teamshot of the Week, Comeback!, Physics Lab), then
Settings and Quit; the menu title, subtitle and sticker text also come from
the catalog.
Play modes go to `LoginScreen` (`login.tscn`), the one login screen of the game:
players join, pick fighter and colour, ready up (empty seats show real join
keys from `InputHub.join_key_labels`), and ESC returns to the menu. Starting
writes a `LobbySession` (`lobby-session.gd`) holding the chosen mode, joined
schemes, button setup, player limit and a `PlayerPicks` snapshot; the mode
scene restores it with `LobbySession.apply_to(hub, picks)`. The lab path
clears the session.

`VersusDirector` + `VersusRules` + `VersusHud` run the competitive mode on
the authored Duel Court arena (`versus/duel-court/arena.tres`): 2+ players,
3 lives each, a fast ball hit costs a life and scores the attacker a hit
point (spikes cost a life, no point), hit cooldown 0.4 s, respawn delay
1.2 s and invulnerability 1.6 s; the last duelist standing wins. The HUD
shows one card per duelist with lives and hits; results offer REMATCH and
MAIN MENU.

### Teamshot (`modules/lobby/teamshot`)

The shared co-op score-attack mode, owned by the framework and proven first
in Kickback!. `TeamshotDirector` restores the login seats like Versus, then
loads `TeamshotRuleset` data (`data/kickback.tres`: arenas, ball specs, enemy
specs), picks an arena at random (never the same one twice), and streams
monsters until the clock or the shared life pool runs out. `TeamshotRules`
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
contributions. A new game ships Teamshot by authoring its own ruleset
resource in its own `tools/authoring/` (Kickback! authors it in
`author-specs.gd`, `_teamshot()`). Tests: `modules/lobby/tests/test_teamshot.gd`.
Other rulesets: `data/comeback.tres` (boomerang chain, Sun Temple arena;
`tests/test_comeback.gd`) in Kickback! and `foodball/data/teamshot.tres`
(Foodball Pass Play) in the Foodball project. A catalog row with
`weekly = true` opens the seeded weekly mode (`tests/test_weekly.gd`).

### Shared series layer: catalog, weekly, replay, accessibility

- **Mode catalog (`modules/lobby/session/`).** `ModeCatalog` (`mode-catalog.gd`)
  loads the resource named by the `giveandgo/mode_catalog` project setting.
  Each `ModeDef` row holds id, title, menu label, note, subtitle, ready text,
  scene, minimum players, optional `ruleset_path`, `weekly` flag and order.
  The catalog also carries `game_title`, `game_subtitle` and `sticker_text`.
  `MainMenu` and `LoginScreen` read it, so a game adds modes by authoring its
  catalog, not by editing menu tables. Kickback! ships
  `modules/lobby/session/data/modes.tres`; Foodball ships
  `modules/foodball/data/modes.tres`.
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

### Campaign (`modules/campaign`)

`CampaignDirector` runs the campaign scene (opened from the shared login).
States: `MAP → PLAYING → RESULTS` (results return to the world map or the
main menu; a loss keeps the same landmark selected).

- Shared login hand-off (`rules/campaign-lobby.gd`, `ui/player-picks.gd` in
  `modules/lobby/ui/`): seats, picks and button setup arrive through
  `LobbySession.apply_to`. `CampaignLobby` holds joined players on the stage
  with their picked skin (`Player.apply_skin`) and freezes them while they
  browse the world map; `enter_map`/`pick_level`/`pick_mode` drive the map.
- World map (`ui/world-map.gd`): a scrolling **tiled** world of 80 × 40 tiles
  of 32 px (2560 × 1280 px) seen through a 1280 × 720 clipped viewport. The
  art is generated by the `tools/art/worldmap/` package into themed pixel-art
  spritesheets in `modules/campaign/art/`: `world-map-tiles.png` (8 × 8 atlas:
  3 ground variants + 1 shore tile per biome for the 10 themes, plus water/
  shallow/foam/abyss tiles), `world-map-props.png` (20 themed 32 px decor
  sprites, 2 per biome) and `world-map-landmarks.png` (ten 64 × 64 landmark
  sprites). The editable grid lives in
  `modules/campaign/data/world-map-layout.json`: 40 rows × 80 chars (`1`–`9`,
  `A` = biome, `.` = sea), `anchors` tile pairs and `anchors_px` landmark
  pixels, plus resolved `water`, `ground` and `decor` rows. Move tiles in
  `grid` or landmarks in `anchors` and run `python tools/generate-assets.py
  map` (it rebuilds the layers and `anchors_px`). `WorldMap` has no hard-coded
  anchor list: `anchor_for(index)` reads `anchors_px` (or `anchors` tile
  centres) from the JSON, so sprites, plates, routes, click targets and the
  camera all follow the layout. `WorldMapTerrain`
  (`ui/world-map-terrain.gd`) builds the `TileSet` in code (two atlas sources)
  and fills three `TileMapLayer`s named `Water`, `Ground` and `Decor` under
  the world node. `WorldMapFx` (`ui/world-map-fx.gd`) draws animated dotted
  golden routes between the anchors, drifting pixel clouds and pulsing sea
  sparkles; landmark sprites, one landmark plate (`ui/world-map-plates.gd`)
  and an invisible click target per level sit in world pixels, so hit areas
  follow the camera. `set_selection` refreshes only plates, tints, marker,
  hints and the camera target — tile layers, FX and landmark sprites stay
  alive; `_process` eases `_camera` to the selected anchor minus half the
  viewport (clamped to the world edges) and moves the world layer by
  `-_camera.round()`. Fixed header, bands, checker strips, burst, sticker,
  link row, hint bar and the settings sheet sit over the viewport.
  LEFT/RIGHT picks a landmark (`CampaignLobby.pick_level` previews its arena
  behind the map), JUMP / ENTER opens its play settings panel: modes are
  icons + colours (leaf / flame / skull, hearts for lives, check for cleared),
  LEFT/RIGHT picks the mode (`CampaignLobby.pick_mode`), JUMP / ENTER starts
  (`start_level`), DASH / ESC backs out (settings → map → main menu). Locked
  landmarks show a lock. The top-right links are every `CampaignSpec.links`
  entry (Lab) plus Quit. `WorldMapLinks`
  (`ui/world-map-links.gd`) draws them and handles their focus: UP (or W)
  focuses the row, LEFT/RIGHT steps, JUMP/GRAB/ENTER activates, DOWN/DASH/ESC
  returns to the landmarks; the focused entry shows an arrow marker and an
  accent colour, and `WorldMap` swaps its hint row to match.
- Flow (`flow/flow-rules.gd`, `flow/flow-def.gd`, `flow/flow-event.gd`,
  `flow/flow-run.gd`, `core/math/flow-meter.gd`): skilled plays charge a team
  FLOW meter shown at the top of the HUD. The rules table lives in `FlowRules`
  as typed `FlowDef` entries (kind, one-word label, charge, score) built by
  `FlowRules.def(kind)` / `FlowRules.kinds()`, and `FlowRules.event(kind,
  position)` returns a typed `FlowEvent`: pass kill 30, bank shot 25 (a shot
  that bounced), long shot 20 (200 px or more), stomp 25, spike kill 25
  (score 30), air catch 10, flawless wave 15 (no one hurt). `FlowRun` has a
  master `enabled` (settings Flow meter switch AND `LevelSpec.flow_enabled`:
  arena 1 ships without flow); while it is off nothing charges, pops,
  shows the meter or pays out. It listens to the director's events and owns
  a `FlowMeter`; callouts show only the one-word label (no numbers). A full
  meter fires a surge that carries the overflow and pays a real reward, in
  order: a bonus life past the mode cap (up to +2 lives), a revive for a
  downed player, otherwise a shield charge for a living player (or +150 score
  if nobody can take it); the banner reads FLOW SURGE! with a word-only reward
  line (BONUS LIVES!, SHIELDS UP!, BONUS SCORE!). Flawless waves show a
  FLAWLESS popup instead of a surge banner so it cannot overlap the
  wave-clear banner. Per-player counters are typed `PlayerStats` objects in
  `CampaignRun.stats` (kills, score, passes, pass_kills, lives_lost, stomps,
  `add(key, amount)`).
- Tutorial (`rules/tutorial-plan.gd`, `ui/tutorial-hints.gd`): on the first
  landmark the plan walks each player through MOVE, JUMP, JUMP ×2, DASH,
  KICK, CATCH, AIM, THROW in order (no stomp lesson), reading the player's
  `did_*` flags and
  auto-advancing on a timeout so nobody gets stuck. `TutorialHints` draws a
  key-icon row (`KeyHint`) above each player's head: keycaps + one action
  word, picked from the player's current device scheme and button setup
  (`TutorialPlan.key_labels`).
- `start_level(level, mode)` configures the `LivesLedger`, resets players and
  balls to one ball per joined player (`reset_balls_for_players`), then
  `_begin_next_wave()` runs the loop: `FIGHTING → REPRIEVE → FINISHING →
  RESULTS`.
- Each wave schedules one spawn callable per enemy (`WavePlan.build_instructions`
  into typed `WavePlan.Instruction` records), scaled by the mode.
- Wave 1 starts with the mode's `start_lives`. A later wave start calls
  `WavePlan.grant_wave_lives`, which only revives downed players: 1 life at
  their spawn point, briefly invulnerable. Living players keep their lives,
  and nothing else is reset between waves: balls, players and other dynamic
  elements stay in place.
- Run state and flow rules live in `CampaignRun` (`rules/campaign-run.gd`):
  state, phase, wave index, score, pending spawns, respawn spots, safe spots,
  reprieve and results timers. `CampaignDirector` only wires the run to the
  stage, HUD and results.
- `_check_threats` runs on every playing tick (also during a reprieve) and
  asks `ThreatSweep.find_hits` for players overlapping spikes (the player's
  hurt box, 4 px inset), enemy shots or hurting monsters (AABB overlap, the
  same rule as the stomp check). Each hit is applied by
  `ThreatSweep.apply_hit(stage, run, profile, ledger, hit)` (shield absorbs,
  otherwise lose a life; with lives left the player calls `begin_respawn()`
  and `ThreatSweep.schedule_respawn` schedules `ThreatSweep.respawn`, bound
  to the player; zero lives = downed; all downed = loss). A player who is
  invulnerable when the reprieve ends is still checked: the moment the
  invulnerability runs out, a spike or monster still overlapping the player
  lands its hit.
- A respawn waits `PlayerTune.respawn_delay`, then revives the player with
  `revive_at` (short invulnerability), `GameStage.blast_enemies` blows away
  monsters within `respawn_blast_radius` and `FeedbackDirector.player_respawned`
  plays the burst. `CampaignRun.respawn_position(slot, death_position, grid,
  half, fallback)` never returns an unsafe spot: the death spot when it is
  safe, otherwise `CampaignRun.safe_spots` (the last safe standing spot), and
  when none was recorded the cell-centre `fallback` (the level spawn), so a
  respawn can never land in spikes or over a pit. The wave clear is checked
  before threats, so a kill on the same tick as a hit still clears the wave.
- HUD (`ui/campaign-hud.gd`) has no panels: corner life entries (slot 0
  top-left, 1 top-right, 2 bottom-left, 3 bottom-right) with the skin portrait
  (`PlayerPortrait.texture`) and hearts in the player's colour, the "WAVE n OF
  m!" banner, the FLOW meter (hidden while `set_flow_enabled(false)`: arena 1
  or the Flow meter switch off) and popups mapped through the camera zoom.
  Score is not shown on the HUD: levels 4 and 5 carry a `scoreboard_cell`
  stone plaque inside the map. On-field popups are one-word reasons only
  (PASS!, BLOCKED, P1 DOWN!, STOMP!, TEAM KILL!, FLOW SURGE!) and the
  `FeedbackDirector.popups_enabled` switch (settings `show_feedback_text`)
  turns every one of them off. `FeedbackDirector.crowd_shake_scale()` scales
  screen shake by player count (1.0 / 0.65 / 0.52 / 0.45 for 1–4 players).
- Settings: `GameSettings` (`core/settings/game-settings.gd`) stores
  `allow_midgame_join` (false), `aim_assist_enabled` (true),
  `master_volume`, `screen_shake`, `fullscreen`, `show_controls_hint`,
  `show_feedback_text` (true) and `flow_enabled` (true) in
  `user://settings.cfg`. `GameChrome.open_settings()` opens `SettingsPanel`
  (eight typed `SettingRow`s) over the pause menu; every change emits
  `settings_changed`, and campaign, arcade and lab call
  `GameChrome.apply_match_rules(stage, playing, aim_assist)` (hub join and
  leave gates, pause-menu Leave entries, `stage.aim_assist_override` — mode
  `aim_assist` while playing, 0 when the switch is off, -1 on the map —
  `stage.set_shake_scale` from `screen_shake` and `feedback.popups_enabled`).
  The campaign's `_sync_rules()` also sets `flow.enabled` from the Flow
  switch and `level.flow_enabled`. Changing control hints replaces the
  profile (`profile_replaced` → `view.apply_profile`).
  `RunReport.update_debug` is gated by `chrome.debug_visible()`.
- `_finish_run(won)` records the win with `RunUnlock.record_win`, opens
  `ResultsPanel` with `RunReport.open_results(...)`: title "STAGE CLEAR!" or
  "GAME OVER", the loss line "Fell on wave X / Y" only on a loss
  (`RunReport.result_lines(won, wave_number, total_waves)`), and one
  `ResultColumn` per player (`RunReport.player_columns(stats, picks,
  player_tune)`): portrait, player colour, P# title, then Kills, Passes,
  Stomps and Lives lost from `PlayerStats` — no score, no waves, no flow
  summary. `ResultsPanel.open(..., actions, columns)` lays the columns out
  side by side. `FeedbackDirector.victory_confetti` plays the confetti.
- Spawns go through `WaveCue`: every instruction opens a `SpawnPortal` at an
  arena spawn point (fixed `WaveSpawn.spawn_id`, or `-1` for a random point
  picked by `WavePlan.pick_spawn_id` clear of players, open portals and the
  last pick), waits `EnemyTune.portal_time`, lets the monster jump out and
  fades the portal. `run.pending_spawns` counts a monster until it jumps out.
- Passing: `CampaignRun.register_ball_touch` marks a pass when a teammate
  touched the ball within `PASS_WINDOW`; the first pass of a play pays
  `PASS_BONUS`, and `defeat_enemy` pays `PASS_KILL_BONUS` when the pass is
  still armed, then clears it. A pass shows the one-word PASS! popup.
- Results: actions WORLD MAP, REPLAY and MAIN MENU (ENTER/JUMP confirms, R
  replays, Q returns to the main menu, arrow keys move the focus).
  `ResultsPanel.open(..., default_id)` focuses `RunReport.default_action(won)`:
  the replay action (RETRY) on a loss and the continue action (CONTINUE) on a
  win. Continue goes to the world map with the next unlocked landmark
  selected (a loss keeps the same one).
- Solo ball growth: in `CampaignDirector._on_enemy_defeated`, a kill with
  `defeat_source == &"ball"` grows the credited `last_hit_ball` one tier when
  only one player is in the run, so solo players keep the growth loop without
  passes.

Data: `CampaignSpec` holds `LevelSpec`s and `ModeSpec`s. `LevelSpec` extends
`StageLayout` (`modules/stage`), which holds the `ArenaSpec`, ball loadout and
`GoalPlacement`s shared with the lab; a level adds its id, text and
`WaveSpec`s, and each wave holds `WaveSpawn` entries that point at
`EnemySpec` resources. `CampaignProgress`
saves beaten level+mode pairs to `user://campaign-progress.cfg`; completing any
mode of a level unlocks the next.

### Arcade Target Rush (`modules/arcade`)

`TargetRushDirector` + `ArcadeWorld`. States: `WAITING → PLAYING → ROUND_OVER`.
Arcade has no lobby screen of its own: the scene restores the shared login
session from `LobbySession` and starts the round at once, otherwise it waits
in `WAITING` and auto-starts when the first player joins. `ArcadeWorld`
handles arena rotation, the target pool (spawn spots, respawn scheduling) and
slime spawns; the director handles scoring, chain, HUD, results and signals.
The original prototype rules are unchanged; its feedback and UI now run on
the shared stage services and tuning resources; results offer PLAY AGAIN and
MAIN MENU.

### Lab (`modules/lab`)

`Lab` loads `res://modules/lab/data/lab-stage.tres` as a `StageLayout`
(wrapping arena, three ball types, three gates), hot-joins players through the
same hub, spawns a slime or bat every `EnemyTune.sandbox_spawn_gap` seconds,
and shows a hint bar. The pause menu opens the tuning
panel; replacing the profile rebuilds the hint and reapplies tuning.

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
  (`EnemyTune`). The shipped `core/tuning/data/kickback-default.tres` stores
  only overrides; the script defaults in `core/tuning/sections/*.gd` are the
  source of truth, and presets store their differences.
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
  from a 128 × 160 atlas, carved-glyph decor tiles over some interior blocks
  (Mossy Ruins only; the other themes keep their original decor tiles),
  deterministic per cell, and animated
  accent-coloured fireflies on top. Atlas order: indices 0–15 autotiles by
  4-neighbour mask (N=1, E=2, S=4, W=8), 16 bouncy pad, 17 spikes, 18–19 decor.
- The theme painters live in the `tools/art/themes/` package: `classic.py`
  (Mossy Ruins reference look: sky, stars, glowing moon, layered ruins, mist,
  vines, fireflies, weathered moss tiles; plus Sky Citadel), `extra.py`
  (Crystal Caverns, Ember Keep, Frozen Spire), `more.py` (Sunken Galleon,
  Clockwork Foundry, Thornwood Canopy, Neon Rooftops, Desert Caravan),
  `bistro.py` + `bistro_bg.py` (the three Foodball kitchens: Mosslight
  Bistro, Hearthspice Kitchen, Moonpetal Patisserie) and `sun.py` (Sun
  Temple). Each theme has its own tile painter and painted 640 × 360
  backdrop. Theme art lives under `modules/arenas/themes/<group>/<name>/`
  with the groups `classic`, `kitchen` and `sun`; `TileTheme` lives in
  `core/art/tile-theme.gd` so the shared theme folders stay within the
  folder-entry limit. `tools/art/worldmap/` generates the layered tiled
  campaign world map (terrain atlas, decor props, landmark sprites, editable
  layout JSON).
- All PNG images and OGG sound clips are produced by
  `tools/generate-assets.py` from `tools/art/*.py`. Drawing and sample
  synthesis use only the Python standard library; OGG encoding calls `ffmpeg`
  (libvorbis), so raw WAV files are never kept in the project.
- Players draw the shared full-colour Go Crew sheet (`tools/art/crew/`):
  the inline shader tints only neutral grey pixels (team-colour cloth) with
  the player colour, keeps ink and each avatar's own colours, and adds a
  hard dark outline plus a player-coloured halo. `PlayerPortrait` applies the
  same tint rule at runtime for UI portraits. Other actors tint shared
  greyscale sprites with colors from their spec or tune, so palettes are data.

## Content pipeline

```
tools/art/*.py + tools/art/audio.py
        │  python tools/generate-assets.py
        ▼
PNG / OGG files ──► godot --import ──► .import sidecars
        │
tools/authoring/*.gd ──► godot --script res://tools/author-resources.gd
        ▼
core/tuning/data/*.tres · core/input/data/input-catalog.tres
modules/*/specs/*.tres · modules/arenas/themes/*/ · modules/campaign/levels/*/
modules/campaign/data/campaign.tres · modules/arcade/arenas/*/ · modules/lab/data/
```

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

Helpers exist for this reason: `player-ball-play.gd`, `player-aim-indicator.gd`,
`stage-contacts.gd`, `stage-debug.gd`, `stage-loadout.gd`,
`player-respawn.gd`, `scoreboard.gd`, `arcade-world.gd`, `threat-sweep.gd`,
`wave-plan.gd`, `tutorial-plan.gd`, `campaign-run.gd`, `campaign-lobby.gd`,
`player-picks.gd`, `run-report.gd`, `run-unlock.gd`, `campaign-view.gd`,
`player-login.gd`, `world-map.gd`, `world-map-links.gd`, `world-map-terrain.gd`,
`world-map-plates.gd`, `world-map-fx.gd`, `tutorial-hints.gd`, `key-hint.gd`,
`player-tempo.gd`, `ui-theme.gd`, `tools/art/worldmap/`, `menu-keys.gd`, `stage-layout.gd`,
`arena-rules.gd`, `results-panel.gd`, `aim-assist.gd`, `game-settings.gd`,
`settings-panel.gd`, `pause-menu.gd`, `run-report.gd`, `pop-style.gd`,
`arena-scale.gd`, `enemy-stuck-probe.gd`, `lobby-session.gd`, `main-menu.gd`,
`login-screen.gd`, `versus-rules.gd`, `versus-director.gd`.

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
renders a row of keycap panels + a one-word action; the tutorial, login,
world map, lab hint and menus all use it so on-screen explanations are
icon-first.

**Pop Ticket motif.** `PopStyle` (`core/ui/pop-style.gd`) carries the bold
series look shared by every game: a rotating twelve-point burst behind each
screen title (`core/ui/art/burst.png`), two-row checker bands on screen edges
(`core/ui/art/checker_band.png`), slanted ribbon stickers, a soft halftone
backdrop and short ink-and-checker fades between screens
(`PopStyle.change_scene`). Main menu, shared login, world map, pause menu,
results panel and the HUDs call it; `tools/art/arenas.py` paints the same
checker top on every bouncy pad atlas tile, and `tools/art/uikit.py` generates
the burst and checker textures.

Campaign icons (mode leaf/flame/skull, lock, check) live in
`modules/campaign/art/`, world-map art and its marker in the same place;
the UI art, buttons and icons live under `core/ui/art/`.

## Testing

- `core/testing/test-kit.gd` (`TestKit`) gives assertions, `track(node)` and
  `wait_physics(frames)`; `cleanup()` frees tracked nodes and resets time scale.
- `tools/run-tests.gd` is a `SceneTree` runner: it scans every `tests/` folder
  under `core/` and `modules/`, loads `test_*.gd`, runs each `test_*` method on
  a fresh instance, and exits non-zero on any failure or script that fails to
  load. Optional substring filters after `--` limit the run (a file runs when
  it matches any).
  `tools/check.sh fast` runs lint plus the arena, stage and campaign rule
  tests (~5 s) while iterating; `tools/check.sh full` runs import, authoring,
  lint and every test before handing work over (219 tests in 35 files).
  `test_arenas.gd` asserts the arena gates on every shipped arena, plus
  accept/reject cases for gaps, gap depth and mirroring; `test_arena_gates.gd`
  covers the two-ended depth gate with asymmetric and mirrored rooms;
  `test_arena_view.gd`
  covers baking, decor, fireflies, lantern seeding and the light passes;
  `test_player_sizes.gd` covers the 12-avatar crew sheet, portrait tinting,
  the compact default, free sizes and one-tile gaps; `test_stage.gd`, `test_balls.gd`,
  `test_tile_mover_safety.gd` (start-inside-wall tunnels plus a seeded torus
  fuzz), `test_contacts_sweep.gd` (offset grid sweeps for every monster) and
  `test_campaign_physics.gd` and `test_settings.gd` cover stomp versus side
  contact, spikes (including on top of timed spikes), wall squeeze
  depenetration and the scrollable settings panel. `tools/check-warnings.py` compiles every script and fails on any
  debugger warning or load error; it takes a lock file
  (`tools/dev/.warn-lock`) so two warning runs never patch `project.godot` at
  the same time, and `--only=<prefix>[,<prefix>]` limits it to some folders.
- Unit tests step actors by calling `_physics_process(dt)` directly for exact
  numbers. Integration tests add directors to the tree, join via
  `InputHub.debug_join(&"kb-left")`, and build tiny campaigns/arenas in code.
- `modules/campaign/tests/test_campaign_real_level.gd` plays the shipped level
  1 through the real director wave by wave (enemies hit directly) and asserts
  the win, score and unlock. `core/audio/tests/test_audio.gd` asserts every
  `Sfx` name resolves to an imported OGG `AudioStream` and that
  `AudioDirector` loads all 27 clips.

## Dev media and demo bots

`tools/dev/capture.sh` records stills (PNG saved straight from the viewport) or
short clips (Movie Maker frames encoded to MP4 with ffmpeg) of any mode at a
moving camera of your choice: `scene=campaign|arcade|lab|versus|login|menu`,
`start`, `level`, `mode`, `unlock`, `players`, `seconds`, `stills`, `out`.
`tools/dev/capture.gd` parses those keys and drives the real scenes (the
login still joins demo seats on the login screen's own hub; menu and login
are UI-only scenes without a stage).

`tools/dev/bot-pilot.gd` (with the route planner in `tools/dev/bot-nav.gd`)
is a demo bot. It writes `PlayerIntent` objects for joined players through
`InputHub.debug_set_intent_override(slot, intent)` (the hub copies them into
the slot intent every poll, so bots use the same path as devices). It chases
goal points supplied by the capture driver (monsters, arcade targets), runs
into the nearest free ball to kick it with its body or dashes through it to
catch it, carries it toward the goal and throws it with DASH. Its
humanization adds reaction gaps, a short hold after a dash-catch and an aim
beat before each throw (`test_humanized_bot.gd`). For targets on
another tier it plans a BFS route over the same wrapping 2 × 2 air graph the
arena gate checks (`BotNav.route`), steers to the next waypoint, and falls
back to the route whenever it gets stuck. It never moves the ball or removes
monsters. `assist=1` (off by default) only keeps players invulnerable, so a
tour can still reach the later waves; `cheat=1` (off by default) teleports a
player stuck for 1.2 s to the next route waypoint. `capture.gd` keys include
`seed` (repeatable runs), `tour` (press through results), `stop_on_win` (end
on the win panel), `map=1|2` (stay on the world map, 2 opens the landmark's
settings panel), `settings=1` (open the settings panel over the pause menu),
`aimpose=1` (hold a ball and aim up-right with P1),
`sweep=1` (verification only: defeat each monster shortly after it leaves its
portal, to walk every wave and the level chain) and `debug=1` (log positions).

`python tools/dev/marketing.py` builds on these drivers to record the game's
marketing kit from `tools/dev/marketing-plan.json`: UI and arena stills,
gameplay clips, `showcase.mp4` plus blurred-background vertical (1080 × 1920)
and square (1080 × 1080) cuts, and a captioned README under
`docs/media/marketing/` (shared tool: `docs/marketing.md`). The `capsules`
group runs `tools/dev/steam-art.gd` for the Go Crew hero key art and every
Steam capsule size (plus library art, page background, logo and client
icon) and writes the store copy (`store/steam-page.md` + `.json`) from the
plan's `store` block; `--only store` rewrites only the store text.
`capture.gd` also knows `scene=teamshot` (`arena=0|1` forces Sunny Yard or
Bumper Loft).

Current stills and clips are committed under `docs/media/`; the dated
work-in-progress history lives in `devlog/` (see `devlog/README.md`).
`GameChrome.debug_visible()` gates debug text in campaign, arcade and lab so
shipped captures stay clean.

## Packaging note

Every module is a folder with its own scripts, data, art and tests, and the
mode modules never use each other's classes. Navigation between modes uses
`res://modules/<other>/<scene>.tscn` path strings guarded by
`ResourceLoader.exists`; the lint lists those edges in `NAV_PATHS`. Shared
pieces sit below the modes (`StageLayout` in `modules/stage/`, `ResultsPanel`
in `core/ui/`). A mode plus `core/` and its lower modules can therefore be
packed as its own `.pck`; leave out another mode folder and navigation to it
is skipped cleanly.
