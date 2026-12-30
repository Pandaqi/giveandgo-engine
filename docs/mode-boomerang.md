# Mode plan: Boomerang (throw pathing, one-throw combos, the return catch)

This document plans a boomerang game on the Kickback! core. Nothing here is
built yet: it names what already ships that can be reused, what must be added
to the shared framework, and a staged path that starts in 2D and keeps 3D as a
later, informed choice. Things marked **proposed** do not exist in the
repository today.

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
| Boomerang flight rule | `modules/balls/behaviors/boomerang-ball-behavior.gd` (`BoomerangBallBehavior`) | Ships as a reference behavior: after `BallSpec.return_delay` seconds of flight the ball homes back to `return_owner` with `return_accel`; catch within `CATCH_RADIUS` (30 px) calls `ball.return_to_owner()`; a full-handed owner keeps it orbiting; the owner's body does not kick a ball that is homing to them |
| Behavior registry | `BallBehaviors.create` (`&"boomerang"` / `&"standard"`) | Ships; there is **no shipped boomerang `BallSpec` `.tres`** yet (specs are match, heavy, blaze) |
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

## The 3D question

"Potentially 3D" is a real design fork, not a rendering detail. Three options,
with honest costs:

| Option | What it is | Reuse from 2D core | New work | Risk |
| --- | --- | --- | --- | --- |
| **A. 2.5D look** | same 2D gameplay plane, 3D models/lighting/parallax drawn by a 3D renderer while physics stays on `Node2D` / `ArenaGrid` | everything: stage, tile grid, players, balls, enemies, UI, tests | art pipeline (models or 2D-in-3D planes), camera depth layer | low; mostly art |
| **B. True 3D movement on a flat plane** (top-down or angled camera) | positions and collisions in 3D on a horizontal play plane (x, z), y locked or only for hops | input hub, tuning, feedback, flow, specs, authoring concepts, arena layout as 2D grid extruded | physics (no `TileMover`/`ArenaGrid`), collision shapes per tile, 3D camera rig, aiming in a 3D plane, wrapping volumes, contact sweeps in 3D | medium–high; `modules/arenas` and collisions are rewritten |
| **C. Full 3D** | throws arc in 3D, boomerangs curve in three axes, players move in a 3D arena, camera follows | input hub, tuning, flow, specs, UI shell, mode flow | everything in B plus 3D path planning, 3D homing, camera collision, 3D art, 3D target placement tools, 3D tests | very high; a different engine layer |

**Recommendation: build 2D first, then Option A if the game needs depth, and
only consider Option B for a dedicated 3D sequel.** Reasons:

- The boomerang idea is strongest when the route is readable in one screen.
  A 3D camera hides parts of the path and makes bank shots and returns much
  harder to read.
- Options B and C replace the exact layer the shared framework is proudest of
  (`ArenaGrid`, `TileMover`, wrapping gaps, openness gates, arena authoring,
  monster probes). None of the gates carry over to 3D without a rewrite.
- Option A keeps every rule, every test and every authoring tool, and still
  gives the game a modern, deep look with 3D lighting and camera parallax.

**If Option B is chosen later**, the framework changes are concrete:

| Framework area | Change needed |
| --- | --- |
| Arena physics | a 3D `TileWorld` sibling to `ArenaGrid`/`TileMover` (cells are columns; collisions via `Area3D`/`CharacterBody3D` or analytic grid checks in x/z) |
| Wrapping | wrap in x/z with the same edge-gap rules; `WrapMath` stays pure and works in 3D with a Vector3 variant |
| Player | keep `PlayerIntent`, tuning and ball play rules; replace `Node2D` movement with a 3D controller on the x/z plane |
| Ball and boomerang | homing, sweeps and `BallSpec` stay rules; positions become 3D and the 2D visuals become 3D nodes |
| Aim | `AimMath` takes a 3D plane direction (pointer ray to plane or right stick mapped to the plane) |
| Camera | a 3D rig that fits the arena footprint instead of `CameraRig` zoom |
| UI | unchanged (`CanvasLayer` on top) |
| Tests | pure rules tests survive; arena/physics tests need 3D equivalents |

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
| 7 (optional) | Option A 2.5D art pass, or a separate Option B 3D prototype | 1–3 weeks |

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
- **3D temptation.** Option A is cheap and safe. Option B should only start
  once the 2D game is fun and has a following; it is a new physics layer, not
  a setting.
- **Catch reliability with wrapping.** Homing across a wrap seam works with
  `nearest_delta`, but a boomerang returning "through" a seam must be tested on
  every arena shape before trials are authored.
