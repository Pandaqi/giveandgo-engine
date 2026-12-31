# Mode plan: Boomerang (throw pathing, one-throw combos, the return catch)

> **Status (Dec 2026): Phase 0 and a 3D versus vertical slice are done; the
> full game is unbuilt.** The shared core ships in the engine:
> `modules/boomerang/` (`BoomerangMath` planar wrap, aim, homing and
> perfect-catch math; `BoomerangFlight` dimension-agnostic throw, return,
> early recall, wrap homing, catch, perfect catch and one hit per target per
> throw; `BoomerangEvents` event table) with `tests/test_boomerang.gd`, plus
> `core/tuning/platformer-motion.gd` (the shared Kickback 2D movement rules,
> reused in 3D at 1 unit = 1 m). Framework hooks ship: `Ball.hits_this_throw`,
> `Ball.register_hit`, `GameStage.report_ball_hit` + `ball_hit_target`,
> `BallBehavior.recall`, `BoomerangBallBehavior.recall`, `time_to_catch`,
> `is_perfect_catch`, and the empty-hand recall press in `PlayerBallPlay`.
> The sibling project `boomerang/` holds everything game-only: the default
> **3D arena brawler** (`sim3d/` + `view3d/`: 16 x 12 wraparound arena of
> islands, houses, bridges, stone blocks and trampolines; four fighters,
> three lives, bots, full 360 aim, stomps, ring-outs, chain, callouts, toon
> models, FX and HUD), the shared `BoomerangSession` with its **2.5D layered
> diorama** and old 3D diorama views, tests for all of it, screenshots and an
> 8 s clip in `docs/media/`, and plans in `boomerang/docs/roadmap.md` and
> `boomerang/docs/look-and-assets.md`. A catch inside the perfect band is
> only perfect with an active catch press (`BoomerangFlight.step(...)
> active_catch`: THROW or DASH just before the return); a plain return is a
> normal catch. Next: a second arena, gamepad/local play, audio, then Phase 1
> (`BoomerangSpec` fields, `TrialSpec`, one trial arena, score targets).
> Things marked **proposed** below are still plans; the 2D core design
> section is the design target.

## High concept

A boomerang is a projectile that comes back. That one rule turns every throw
into a small plan: where it flies out, what it touches on the way, how it
curves home, and whether you are standing in the right place to catch it when
it returns. The game is about **throw pathing** (reading and shaping the
route), **combos in one throw** (hitting several things before the catch),
and **the catch** (timing the return to keep the chain alive).

**Pillars**

1. **One throw, many hits.** The score comes from how much a single throw
   does before it comes home, not from mashing throws.
2. **The path is the puzzle.** Arena geometry (walls, posts, gaps, wrap
   seams) is the real target list. A good player sees the route before the
   throw.
3. **The catch is the combo button.** Catching on return keeps the boomerang
   and the chain; dropping it or letting it bounce wastes the setup.
4. **Readable physics, no hidden rules.** The same boomerang behaves the same
   way every time; skill comes from planning and timing.
5. **Grows out of the existing core.** The 2D version reuses the stage, the
   360° aim, the tile arenas and the boomerang `BallBehavior` that already
   ships as a reference.

## What already ships

| Piece | Where | State |
| --- | --- | --- |
| Boomerang flight rule | `modules/balls/behaviors/boomerang-ball-behavior.gd` (`BoomerangBallBehavior`) | Ships: after `BallSpec.return_delay` seconds of flight the ball homes back to `return_owner` with `return_accel`; catch within `CATCH_RADIUS` (30 px) calls `ball.return_to_owner()`; a full-handed owner keeps it orbiting; the owner's body does not kick a ball that is homing to them |
| Behavior registry | `BallBehaviors.create` (`&"boomerang"` / `&"standard"`) | Ships; one boomerang `BallSpec` ships for the Lab and the Comeback! Teamshot chain (`data/comeback.tres`); no trial specs yet |
| 360° aim, hold/release throw, aim assist, curve + corner assist | `PlayerBallPlay`, `AimMath`, `AimAssist`, `BallFlight` | Ships |
| Bounce count, throw origin, throw slot | `Ball.bounce_count`, `throw_origin`, `throw_slot`, `bounced` signal | Ships |
| Arena grid, wraps, gates, pads, timed spikes | `modules/arenas/` + `tools/authoring/arena-gates.gd` | Ships |
| Stage, actors, feedback, camera, hit-stop, audio, input hub | `modules/stage/`, `core/` | Ships |
| Meter and skill events | `FlowMeter`, pattern of `FlowRules`/`FlowDef`/`FlowRun` | `FlowMeter` ships; the rules table is campaign-owned |
| Tuning sections per mode | `TuningProfile.extra_sections` | Ships |
| Shared login, menu, results, pause, chrome | `modules/lobby/`, `ResultsPanel`, `GameChrome` | Ships |

## The 2D core design

### Throw shapes

A throw has two phases: **outbound** (ball physics, `BallSpec` values, aim
assist on Easy only) and **return** (homing to `return_owner`). The design
adds explicit control over the return without new buttons:

| Control | Rule (proposed) | Why |
| --- | --- | --- |
| Return timing | `BallSpec.return_delay` and `return_accel` stay the main knobs | Tuning a slow, wide arc vs a fast tight loop changes every puzzle |
| Aim while it is out | holding THROW again with empty hands calls the boomerang early (homing starts now) | Lets a skilled player cut the outbound path short to line up the return |
| Curve | the throw inherits the thrower's movement (already `throw_velocity_inherit`) | running throws bend; standing throws go straight |
| Wall bounce | the boomerang bounces off solid tiles with the ball restitution; each bounce is counted (`Ball.bounce_count`) | bank shots are the core scoring route |
| Wrap seams | the boomerang uses `grid.nearest_delta` for homing, so it returns across the seam instead of across the screen | wrapping arenas become pathing puzzles |

### One-throw combos

A **combo** is the number of distinct things a single throw hits before the
catch. Hits are counted per target per throw so one target cannot be farmed by
an orbiting boomerang.

| Combo event | Example | Proposed score / charge |
| --- | --- | --- |
| Target hit | crystal shard, practice dummy | 100 × combo index |
| Bank before first hit | bounce off a wall, then hit | +50 % on that hit |
| Double bank | two walls before a hit | +50 % again |
| Pinball (3+ different targets in one throw) | post → target → target | `PINBALL!` bonus and flow charge |
| Long return catch | catch after the boomerang travelled 300+ px | `LONG CATCH!` charge |
| Perfect catch | catch in the last 20 % of the return window (see below) | chain keeps its multiplier, bonus charge |
| Re-throw chain | throw again within 0.4 s of a catch | next throw starts at the current chain step |

The chain resets when the boomerang touches the floor and stops, or when the
player gets hit. It steps up (1×, 2×, 3×, capped) on every catch.

### The return catch and the perfect catch

- **Normal catch:** the boomerang comes within the catch radius and the
  thrower has room (`return_to_owner` already does this). Works as shipped.
- **Perfect catch (proposed):** a short window just before the boomerang
  reaches the thrower, during which pressing THROW/dash toward the returning
  boomerang catches it with a flash and full flow charge. Missing the window
  still catches normally; the perfect catch only rewards timing.
- **Active catch (proposed):** catching with a dash or a body kick in the
  return window is also a catch; the existing body-kick exception for a homing
  ball already keeps the thrower's body from swatting it away.
- **Dropped return:** a boomerang that hits the floor and comes to rest stays
  in the arena as a normal loose ball; walking to it or dashing through it
  picks it back up (existing catch rules). It is never lost forever.

### How targets make pathing a puzzle

Targets and obstacles come in three kinds, described with existing spec
patterns:

| Kind | Proposed spec / node | Interaction with a throw |
| --- | --- | --- |
| **Score target** | `ScoreTarget` (like `ArcadeTarget`) | hit by a player-touched boomerang; worth more per combo index; respawns after a delay |
| **Bouncer** | `EnemySpec` with a `boomerang_post` behavior, or a new arena tile kind `POST` | a stationary post that reflects the boomerang with a fixed boost; no health, never defeated |
| **Blocker** | tile `SOLID` or `EnemySpec` with a `stone_wall` spec | stops the boomerang (it falls), forcing the player to route around it |

**Target layout is authored, not random.** Each trial is a hand-authored set
of targets, bouncers and blockers on a wrapping arena, checked by a path
gate: a trial must be solvable in one throw for a par score (see tests).

## Enemies and hazards

| Foe | Type | Behavior (proposed) | Why it fits |
| --- | --- | --- | --- |
| **Shard Crystal** | ROOTED | fires a slow bolt on a timer; shattered by one hit or by a boomerang passing through it | static target that also pressures the player |
| **Wooden Post** | ROOTED (no contact damage) | reflects the boomerang with extra speed; can be placed anywhere in open air | turns a straight throw into an angle |
| **Stone Pillar** | ROOTED | blocks the boomerang path, cannot be broken by a throw | makes the player plan the route |
| **Drift Wisp** | FLOATER | floats toward the thrower; only hits that come from behind defeat it | rewards curved returns |
| **Spitter** (existing) | ROOTED | as in the campaign | hazards that punish slow catches |

Only the Drift Wisp needs real movement AI; the rest are static behaviors on
the existing `Enemy` base, so `EnemyStuckProbe` categories stay simple
(ROOTED and FLOATER already exist).

## Mode structures

| Mode | Players | Shape | Win / score |
| --- | --- | --- | --- |
| **Trials** (main) | 1–4 co-op | 20–30 hand-authored single-screen trials grouped into worlds of 5; each trial has a par score and a target quota in a time limit | clear the quota; stars for par, no-drop and under-time. Solo and co-op share trials: co-op splits targets and allows passing a caught boomerang (`BallFlight` pass growth boosts it) |
| **Trial Rush** (arcade) | 1–4 | one random trial, 90 s, targets respawn | highest combo chain |
| **Duel** (versus) | 2–4 | small wrapping arenas, each player has a boomerang; a returning boomerang can be caught by anyone who reaches it first; first to 5 hits | reuses `VersusDirector`/`VersusRules` pattern, with boomerang specs per player |
| **Relay** (co-op variant) | 2–4 | one boomerang, players must catch and re-throw along a route without letting it rest | time attack |

Trials carry the game; the other three are cheap variants on the same rules
and can ship later or be cut.

## Arena design for boomerangs

Boomerang arenas are the same 32 × 18 tile `ArenaSpec` wrapping arenas as the
campaign, minted with `MapBuilder` and gated by `arena-gates.gd`, with these
differences:

- **Open lanes matter more than platforms.** `ArenaOpenness` thresholds stay
  the floor, but boomerang trials are tuned for long lines between bouncers
  and targets; the target layout is what is hand-checked.
- **Fewer gaps per axis, wider gaps:** 1–2 wrap gaps per axis, 3–4 tiles wide,
  so a boomerang can leave one side and come back on the other.
- **No bouncy pads on trial arenas in world 1** (they make paths chaotic);
  pads return later as deliberate route elements.
- **Timed spikes** give moving timing windows without permanent unfairness.
- **Trial data** is its own resource list (proposed `TrialSpec`: `arena`,
  `targets`, `bouncers`, `blockers`, `par_score`, `time_limit`, `quota`,
  `start_positions`), authored by `tools/authoring/author-boomerang.gd`.

## UI, feedback and audio

- **Aim preview:** a short dotted arc in front of the thrower (first 0.25 s of
  the planned path), not a full trajectory prediction. It teaches direction
  without solving the puzzle.
- **Combo callouts** as word-only popups, matching the campaign: `BANK!`,
  `DOUBLE!`, `PINBALL!`, `LONG CATCH!`, `PERFECT!`, `CHAIN ×3!`.
- **Pitch ladder:** every catch in a chain plays the catch sound one step
  higher (the prototype notes in `todo-personal-2.md` already ask for this);
  the ladder lives in `FeedbackTune` or the mode's tune section.
- **HUD:** unboxed, using `UiKit` and `PopStyle`: score and chain at the top
  centre, trial timer and quota in the corner, targets left on the trial.
- **Return indicator:** a small ring or arrow on the boomerang toward the
  thrower while it is homing, so the catch is always readable.

## The 2.5D presentation plan (the 2D game, made deep)

2.5D means the gameplay stays exactly as designed in section 3 — `Node2D`,
`ArenaGrid`, `TileMover`, tile physics and every pure test — while the
presentation gains depth. It comes in two tiers; build Tier 1 first.

### Tier 1: 2D renderer, layered diorama

| Layer | Content | Technique |
| --- | --- | --- |
| Sky / far | gradient, moon or sun, slow clouds | `Parallax2D` (scroll and repeat), palette from the theme |
| Far props | floating islands, distant towers, giant cups | sprite sheet, darker and bluer tint, small parallax factor |
| Playfield | tiles, targets, bouncers, blockers | existing `ArenaGrid` tiles and theme painter; normal-mapped `CanvasTexture` for walls so lights react |
| Light pass | warm torch/lamp pools, target glow | `PointLight2D` / `DirectionalLight2D` with `CanvasModulate` for ambient; a normal map per theme tile |
| Actors | players, boomerangs, enemies | existing sprites with the thick `PixelOutline` halo, y-sorted, soft blob shadow under each |
| Near props | grass tufts, chains, banners, foreground leaves | slightly blurred or darkened, larger parallax factor, drawn above actors |
| Post | vignette, subtle bloom on emissive parts | full-screen `ColorRect` shader with `hint_screen_texture` (no depth buffer needed) |

Depth cues that stay readable: actors always sit on the crisp playfield layer;
no depth-of-field or blur ever touches gameplay sprites; foreground props stay
below 25 % screen coverage and stay on the outer 15 % of the screen;
bloom only affects additive emissive textures (targets, boomerang trail).

Work items (proposed): `StageDiorama` (`modules/stage/` sibling scene that
reads the active `ArenaSpec` + theme), a `theme_depth.gd` per theme listing
layers, light positions, prop sheets and parallax factors, three small shaders
(`diorama_post.gdshader`, `glow_pulse.gdshader`, `soft_shadow.gdshader`), and
art in the existing Python generators (`tools/art/`). No gameplay code changes,
so every existing test stays valid; add one screenshot comparison test per
theme.

### Tier 2: 3D renderer, 2D gameplay (optional upgrade)

A `Node3D` diorama renders the room (floor from the tile grid, extruded wall
tiles, props, lights, shadows, a fixed 3/4 orthographic or narrow-FOV camera)
while the simulation stays in 2D. A `DioramaSync` node copies the 2D actor
positions to 3D sprites/quads every physics tick (one-way: visuals never feed
physics). Wrapping arenas render the seam by drawing the remote side of the
room. Benefits: real shadows, light shafts and normal-mapped tiles with almost
no gameplay risk. Costs: a second stage scene to maintain, an art pass for
extruded tiles, and a renderer split to test (Forward+ target, Compatibility
fallback with shadows off).

**Recommendation: ship the 2D game with Tier 1 2.5D art. Treat Tier 2 and the
3D build below as separate, gated projects.** The boomerang idea is strongest
when the route is readable on one screen; a free 3D camera hides parts of the
path and makes bank shots and returns harder to read.

## The 3D build plan (in the spirit of Boomerang Fu)

The 3D game is a separate project (`boomerang3d/`) that shares design rules,
UI kit, input hub, tuning, flow math, marketing pipeline and art direction with
the 2D game — not the 2D arena physics. Boomerang Fu is the reference for
feel: a top-down angled camera, small chibi fighters on a floating diorama
arena, one-button throws that curve back, and instant readable rounds.

### Design translation from 2D

| 2D rule | 3D version |
| --- | --- |
| X/Y play plane, gravity pulls down | X/Z play plane, gravity pulls -Y; players can hop but the fight stays on the plane |
| 360° aim on 8-way stick | aim from the stick projected on XZ (right stick or move direction + button); pointer aims through a camera ray onto the plane |
| Boomerang flies straight, homes back | same curve in XZ with a small hop in Y for style; return homing still uses a 2D-style nearest-delta on the arena bounds |
| Wrap seams on tile edges | arena is a floating island; edges are open air (fall-out = self knockout) with optional bouncy rims or wrap portals as later arena gimmicks |
| Tile creatures (ROOTED/FLOATER) | static 3D hazards and pickups on the island, same behavior scripts ported to 3D nodes |
| One-throw combos, perfect catch, chain | unchanged rules; catches use a 3D sphere overlap around the thrower |
| Trials, Trial Rush, Duel, Relay | same four modes; Duel becomes the headline local-versus mode (2–4 players, last one standing / first to 5 hits) |

### Architecture choices

- **Engine:** Godot 4.8, Forward+ (needed for screen-space normal/depth
  reads and SSAO/SSIL); keep a Compatibility fallback path with depth-only
  outlines for low-end laptops.
- **Players:** `CharacterBody3D` with a capsule (radius 0.35 m, height 0.9 m),
  snappy acceleration, coyote-free short hop, air control; state machine
  `idle / move / throw / dash / stunned / respawn`.
- **Boomerang:** pure kinematic `BoomerangMath` (outbound velocity, drag,
  return steering with max turn rate, catch radius) stepped in
  `_physics_process`; the `Boomerang3D` node only draws and sweeps
  (`SphereCast3D` / `intersect_ray`) against targets. Pure math stays unit
  testable without a scene.
- **Arena:** authored as a small `Arena3DSpec` (floor polygon/grid, holes,
  spawn points, hazard and target anchors, bounds) built from modular meshes;
  colliders are `StaticBody3D` trimesh or box shapes. A bounds gate checks
  spawn clearance, fall edges, throw lanes and target reachability (the
  equivalent of `arena-gates.gd`).
- **Camera:** one shared `Camera3D` for all local players (couch co-op, no
  split screen): pitch about -42°, FOV 38–45, distance fits the island, soft
  follow to the centroid, small zoom out when players separate, never rotates.
- **Determinism:** fixed 60 Hz physics, state seeded by round seed, replay
  recorded as `PlayerIntent` tapes like the 2D games; tests step the math
  directly.
- **UI:** the shared `UiKit`/`PopStyle` on a `CanvasLayer`, plus 3D-to-2D
  markers (target pips, off-screen arrows).

## 3D environment, lighting and shaders

### Environment design

- **Floating diorama islands:** each arena is a chunky tabletop slice with
  visible thickness, hanging roots/chains, and a wide sky/backdrop dome
  behind it. Themes: Picnic Garden, Dojo Courtyard, Rooftop Kitchen, Frozen
  Pond, Starry Shrine, Toy Shelf.
- **Modular kit per theme:** floor tiles (1×1 m), edge trims, corner bumps,
  3–6 props, 2 hazard meshes, 1 target mesh, a sky gradient and a particle
  set. Build the kit in Blender, export glTF 2.0 (.glb), import into Godot.
- **Scale and readability:** 1 unit = 1 m; fighters 0.9 m tall with 1.2 m
  silhouettes at the camera; targets emissive; hazards dark with warning
  stripes; arena floor mid-value, background darker and desaturated so
  players and boomerangs pop.
- **Lighting:** `DirectionalLight3D` key light (45° from the camera side,
  shadows on, 2 shadow splits), one cool fill `OmniLight3D` opposite, two
  warm practical lights per arena for mood, `WorldEnvironment` with AgX or
  Filmic tonemapping, subtle ambient light from the sky colour, glow enabled
  for emissive targets/trails, SSAO on Forward+ (medium), optional SSIL and
  volumetric fog only on the High preset. Baked lightmaps are optional; real
  time shadows with low split counts are enough for dioramas.
- **Materials:** mostly untextured palette materials (vertex colour or a
  256 px palette atlas per theme) run through one toon shader, so new skins
  are palette swaps and team colours are shader parameters (matching the
  colour-blind pattern rules of the 2D games).

### Shaders and screen-space effects

| Effect | How | Notes |
| --- | --- | --- |
| **Screen-space toon outline** | full-screen quad on a `CanvasLayer` with a shader reading `hint_screen_texture`, `hint_depth_texture` and `hint_normal_roughness_texture`; Roberts-cross edge detect on depth + normals, ink colour mixed from the local pixel darkened and tinted | one effect for all geometry; thickness in screen pixels scaled by resolution (2–3 px at 1080p), constant screen width; skip sky and particles with a mask |
| **Character outline** | inverted-hull pass: duplicate mesh, expand along normals, front-face culling, unshaded ink colour; thickness in world units so it stays bold at any distance | per fighter and boomerang; pairs well with the screen pass |
| **Toon lighting** | custom spatial shader: 3-step N·L ramp, hard rim light in team colour, one specular band, emission for patterns | reads the same lighting rig; keeps flat shapes clean |
| **Hit flash / impact** | emission spike + screen flash via a `ColorRect` shader; hit-stop scales `Engine.time_scale` briefly | reuse the 2D feedback tuning numbers |
| **Trails and shockwaves** | `Trail3D`-style ribbon mesh or a simple quad strip behind the boomerang; expanding ring mesh on catch | colour matches team palette |
| **Post stack** | glow, tonemap, slight vignette; bloom only on emissive targets and trails | keep Depth of Field off during play |

Godot implementation note: use `hint_screen_texture` sampling with
`textureLod` on the screen texture or a `Viewport` copy for edge detection;
the normal-roughness buffer is Forward+ only, so the fallback shader does
depth edges only. Prototype the outline quad first (it is the single biggest
look decision) before modelling content.

## 3D asset sources and pipeline

**In-house first:** the chibi fighters and modular kits are simple low-poly
shapes; Blender (free) with a 30–60 minute tutorial-level skill covers them.
Budget: fighters 3–6k triangles (7–9 mesh parts: body, head, ears/hair, two
arms, two legs, weapon/boomerang), props 200–1500 triangles, arena kit
15–40k triangles total, palette atlases 256–512 px, no normal maps required
beyond a simple baked AO or matcap.

| Source | License | Use |
| --- | --- | --- |
| Original models in Blender (recommended) | own asset | characters, boomerangs, arenas, props, VFX meshes |
| Quaternius packs (quaternius.com) | CC0 | base low-poly animals, food, nature kits to rework or kitbash |
| Kenney assets (kenney.nl) | CC0 | prototyping kits, audio, fonts, UI parts |
| Poly Pizza (poly.pizza) | CC-BY / CC0 per model | filler props; record author in the credits file |
| Sketchfab (CC0 / CC-BY filter only) | per model | one-off hero props; keep a license log |
| itch.io 3D packs (filter CC0 / CC-BY) | per pack | animations, environment packs |
| Mixamo or AccuRig + own keyframes | Mixamo terms / own | humanoid animation baselines; retarget to the simple rig, or hand-key 4–6 clips (idle, run, throw, dash, stunned, cheer) |
| Freesound / OpenGameArt audio, or the internal synth tools | CC0 / CC-BY | hits, whooshes, music; log every file |

Pipeline: Blender → glTF 2.0 (`.glb`, applied transforms, one material per
palette, metres) → Godot `Import` with shared import defaults for 3D
(no auto-LOD needed under 10k tris) → `resources/characters/`,
`resources/arenas/<theme>/`, `resources/audio/`. Keep an `ASSETS.md` license
log next to the resources and a `tools/authoring/author-boomerang3d.gd` that
writes `Arena3DSpec` and fighter data from tables, mirroring the 2D projects.

## Data model mapped to existing classes

| Concept | Existing class / hook | Proposed addition |
| --- | --- | --- |
| Boomerang item | `BallSpec` (`behavior = &"boomerang"`, `return_delay`, `return_accel`) | new `BoomerangSpec` fields on `BallSpec`: `perfect_catch_window`, `early_recall_enabled`, `bounces_before_return` (or a mode tune section) |
| Bounce/curve rules | `Ball`, `BallFlight`, `BallTune` | `bounce_count` already exists; add `hits_this_throw` counter for combos |
| Trial scenes | `StageLayout` (arena, ball loadout, goals) | `TrialSpec` extends `StageLayout` with targets, bouncers, blockers, par, quota, timer |
| Targets | `modules/arcade/arcade-target.gd` pattern | `modules/boomerang/boomerang-target.gd` |
| Static foes | `EnemySpec` + `EnemyBehavior` | `boomerang_post`, `stone_pillar`, `shard_crystal` behaviors |
| Tuning | `TuningProfile.extra_sections` | `BoomerangTune` resource (return/catch/combo/pitch ladder numbers) |
| Skill meter | `FlowMeter` + `FlowRules` pattern | `ComboRules` table of `FlowDef`-shaped entries, `ComboRun` |
| Modes | `TargetRushDirector`, `VersusDirector` pattern | `TrialDirector` (trials + Trial Rush), Duel uses the versus shell |

## What must be added to the shared framework first

1. **`FlowDef`/rules table moves to `core/`.** `FlowRules` lives in
   `modules/campaign/flow/`, and modes must not import each other. Move the
   `FlowDef`/`FlowEvent` shape (or a generic `EventTable`) into `core/math/`
   so the boomerang mode and Foodball each own a table.
2. **Per-throw hit tracking and "skill hit" signals.** `Ball` knows
   `bounce_count` and `throw_slot`; add a generic `hits_this_throw` counter
   and a `ball_hit_target(ball, target, position)` signal on `GameStage` so
   any mode can score one-throw combos. (Campaign can ignore it.)
3. **Active recall hook.** `PlayerBallPlay` and `Ball` need a small hook for
   "player pressed throw with empty hands while their boomerang is out" that
   calls `behavior.recall(ball)`; `BallBehavior` gains a default `recall()`
   no-op.
4. **Perfect catch window in the behavior.** `BoomerangBallBehavior` exposes
   time-to-return so the player/mode can time a perfect catch and play the
   pitch ladder.
5. **Reusable score-target node.** The arcade target is mode-local; a
   `ScoreTarget` in `modules/stage` (or `modules/goals`) lets trials, Foodball
   windows and future modes share hit detection, visuals and feedback.
6. **Data-driven main menu and login entries** (also listed in the Foodball
   plan) so the boomerang mode is one resource entry, not new hardcoded rows.
7. **Booleans the mode needs in `BallTune`/`BallSpec`:** a `no_gravity` or
   low-gravity boomerang profile is just data (already supported via
   `gravity_scale`); nothing to add for the basic 2D version.

## Test and gate plan

- **Pure rules:** combo counting (one hit per target per throw), chain steps,
  perfect catch window, par/star thresholds, mode scaling, return/catch rules
  (copied from `BoomerangBallBehavior` behavior tests and extended).
- **Integration:** a trial with one bouncer and two targets is cleared in one
  throw by a scripted `PlayerIntent`; a full trial is won through the real
  director; the catch returns the boomerang to the thrower's hands.
- **Arena gates:** every trial arena passes `ArenaGates.base_problems`,
  `ArenaOpenness`, clearance and (where creatures are used) the monster probe,
  plus a new **trial solvability gate** (a small search over throw angles and
  bounces must reach the quota within the timer).
- **Media:** a still and a short clip per world in `docs/media/boomerang/`.

## Implementation phases

| Phase | Work | Rough effort |
| --- | --- | --- |
| 0 | Framework gaps 1–4 (event table in core, hit counter, recall hook, perfect catch) + tests | 2–3 days |
| 1 | Shipped `BoomerangSpec` data, `TrialSpec`, one trial arena, score targets | 2–3 days |
| 2 | `TrialDirector` + HUD + results on one trial; throw → catch → combo loop playable | 3–4 days |
| 3 | Bouncers, blockers, post/crystal behaviors, trial solvability gate | 3–4 days |
| 4 | 20–30 trials authored and gated, par scores, star ratings | 5–8 days |
| 5 | Duel and Relay variants on the same rules | 3–4 days |
| 6 | Audio pitch ladder, callouts, aim preview, art pass, playtests | 3–5 days |
| 6.5 | 2.5D Tier 1 art pass: `StageDiorama` layers, normal-mapped tiles, lights, post shader, one screenshot test per theme | 4–6 days |
| 7 (optional) | Tier 2 3D-renderer diorama behind the same 2D simulation | 1–2 weeks |
| 3D-0 (separate project) | Vertical slice: one arena kit, two fighters, BoomerangMath, camera rig, screen-space toon outline + toon shader, catch/dash loop, local versus with bots | 2–3 weeks |
| 3D-1 | Content build: 6 arenas, 8–12 fighters, 4 player local versus, Trials and Relay, audio, menus, Steam build | 6–10 weeks |

### 3D go/no-go gate

Start 3D-0 only after the 2D game has shipped and its core loop has proven fun
with real players. The vertical slice is a success when: the outline and
toon look reads cleanly in screenshots at 1280 x 720; a four-player versus
round on the first island is fun within one evening of playtesting; the
60 Hz simulation keeps camera and boomerang catches readable; and it holds
60 fps on the Intel UHD 620 test laptop at 1280 x 720 (Low preset) with
outlines on. If any of those fail, stay on the 2D + 2.5D track.

## Risks and open questions

- **Is the boomerang fun to control?** The behavior ships but has no shipped
  spec and, as far as this plan knows, has not been playtested in a full game
  loop. Phase 1 should be a paper prototype plus a quick tuning pass on
  `return_delay`, `return_accel` and gravity before building 30 trials.
- **Aim assist vs pathing.** Aim assist bends throws toward targets; the
  boomerang game is about pathing, so aim assist must be off or very mild in
  Pro and Trials by default (it is a per-mode `ModeSpec.aim_assist` value).
- **One throw, many hits can trivialize trials.** Per-target hit caps per
  throw, blockers and bouncer geometry are the main knobs; the trial
  solvability gate must also report the *best possible* score so par scores
  stay meaningful.
- **3D scope.** A 3D build is a new project with new physics, camera, art and
  tests. Keep it behind the go/no-go gate above; the 2D + 2.5D game must not
  wait for it.
- **3D outline cost.** The screen-space outline needs the normal buffer in
  Forward+; plan and test the depth-only fallback before promising the look on
  low-end hardware.
- **3D asset volume.** 8–12 animated fighters and 6 arena kits is the bulk of
  the work. Reuse palette swaps, modular kits and CC0 base meshes before
  modelling unique pieces.
- **Catch reliability with wrapping.** Homing across a wrap seam works with
  `nearest_delta`, but a boomerang returning "through" a seam must be tested on
  every arena shape before trials are authored.
