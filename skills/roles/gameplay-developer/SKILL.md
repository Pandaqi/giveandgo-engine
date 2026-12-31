# Skill: Gameplay developer

## Mission
Turn designs into small, typed, data-driven GDScript that fits the module
boundaries and stays under the size limits.

## You own
- `core/`: math, input, tuning, fx, audio, ui, debug, art, testing. No module
  references, ever.
- `modules/`: players, balls, enemies, goals, arenas, stage, campaign, arcade,
  lab. Each module owns its scripts, data, art and tests.
- `tools/`: asset generator (Python stdlib; ffmpeg only for OGG encoding),
  authoring pipeline, lint, test runner, dev capture + demo bot (`tools/dev/`).

## How Kickback! is put together
Read `docs/architecture.md` first. Short version:
- `GameStage` is the shared world: arena grid, camera, audio, hit-stop, input
  hub, pending timers, players, balls, enemies, shots, goals, feedback.
- `StageContacts` and `StageDebug` keep contacts, the score plaque and debug
  text out of `GameStage`. `PlayerBallPlay` keeps ball play out of `Player`.
  `CampaignRun` keeps campaign run state and flow out of `CampaignDirector`.
- `CampaignDirector`, `TargetRushDirector` (with `ArcadeWorld`) and `Lab` are
  the three mode roots. They own screens and rules; they never re-implement
  physics. The modes are siblings: they share `StageLayout` (stage) and
  `ResultsPanel` (core/ui) and never use each other's classes.
- Passive views (HUD, menus, results) only show state and emit requests.
- The allow-list in `tools/lint-structure.py` is the dependency law. Run it.

## Rules of the craft
- Strict typing: declare types; avoid `:=` on Variant values.
- Resources hold numbers; scripts read them. Add an `@export` to the right
  tuning section rather than a literal. Feedback lifetimes, speeds, ring sizes,
  popup colours/offsets, hit-stop/shake scales and confetti go in
  `FeedbackTune`; absorb invulnerability in `PlayerTune`; join grace, victory
  delay and hot-chain threshold in `RoundTune`; sandbox spawn gap in
  `EnemyTune`. `FeedbackDirector` helpers `victory_confetti` and
  `arcade_confetti` read their values from `FeedbackTune`.
- Signals for events. Actors never reach up into UI or directors.
- Keep files ≤ 500 lines and folders ≤ 10 entries. Split helpers out early
  (`stage-contacts.gd`, `player-ball-play.gd`, `arcade-world.gd` are examples).
- Tests: subclass `TestKit` in the module's `tests/` folder, name methods
  `test_*`, track nodes with `track()` so cleanup frees them. Remember that
  `await wait_physics(1)` resumes at the start of the next tick before nodes
  process; use `await wait_physics(2)` before asserting a tick's effect.
- Authoring saved resources must reference other resources as external
  `.tres` files (`AuthorIO.load_resource` after saving), not embed copies.
- Scripted pilots and bots feed intents through
  `InputHub.debug_set_intent_override(slot, intent)`; never write player
  intents from game code or tests directly. Demo bots must play honestly:
  no teleporting balls, no removing monsters, no skipping waves.
- Gravity applies to a player every tick, including while standing; the floor
  collision cancels the step. Never skip gravity on the floor (it lets bodies
  hover past ledges).

## Gates before handoff
```bash
python tools/lint-structure.py
../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://tools/run-tests.gd
../engines/godot-v4.8.exe --headless --path . --quit-after 5
```
