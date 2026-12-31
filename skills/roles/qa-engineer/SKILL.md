# Skill: QA engineer

## Mission
Prove that the game still works after every change, with fast headless gates
and a quick look at the actual pixels.

## Gates
Run these from the project root (Git Bash on Windows):

```bash
# Fast check while iterating (~5 s): lint + arena, stage, campaign rule and director tests
bash tools/check.sh fast

# Full check before handing work over: import + regenerate resources + lint + every test
bash tools/check.sh full

../engines/godot-v4.8.exe --headless --path . --quit-after 5
```

Run one or more test files or folders with substring filters after `--`:
```bash
../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://tools/run-tests.gd -- test_arenas test_campaign_rules
```

## What is covered by tests
29 files, 176 tests: math, input hub (including the leaving gate), tuning + presets + GameSizes, settings (fixed-height scroll container, focused row kept in view), audio (every
`Sfx` name loads as an OGG `AudioStream`, `AudioDirector` loads all clips),
arenas/grids, arena design gates on every shipped arena (1–3 edge gaps per
axis of 2–4 tiles and at most 3 tiles deep, corners walled, mirror symmetry,
open ratio 38–78 % with tight ≤ 62 %, 2 × 2 clearance graph, pad headroom and
spike placement), gap, gap depth (both wrapped-in edges), mirror and placement
reject cases, the two-ended depth gate on asymmetric and mirrored rooms
(`test_arena_gates.gd`), timed spikes (rest/extend/warn cycle),
ArenaView (null/valid bake, bottom-row blit bounds, decor rune placement and
pixels, firefly seeding, lantern seeding under ceilings and the light pass
uniforms), TileMover start-overlap depenetration (no wall or torus
tunnelling, seeded torus fuzz in `test_tile_mover_safety.gd`), a full offset
contact sweep for every monster (`test_contacts_sweep.gd`), balls (wrapped
trail split at the seam, wall squeeze and torus
block swats), players (movement and ball play; the 12-avatar Go Crew sheet
and portrait tinting, compact 1 × 1 default, free sizes and one-tile gap
fit), enemies (4 monsters, damage rules, deterministic patrol, wall and
higher-platform flips, chase only within sight), goals, shared stage (joints,
boons, contacts, timers, score plaque, one ball per joined player, stomp that
needs a held ball and keeps it, side contact versus clean top stomp, standing
in or on spikes), campaign physics (timed spike pop-out, spike respawn on
safe ground, falling side touch in play), balls,
players (hold-to-aim 360° aim, release to throw, swept dash-catch with its
grace window, ground shadow drop/scale, kick without catch lockout), campaign
rules (lives, wave plan, report, progress unlock, data shape, threat sweep,
CampaignRun login/map flow, tutorial plan steps, timeouts and per-device key
labels, fighter picks and safe respawn spots), campaign director (login →
world map → run, ready-up hand-off, landmark and mode picks, map settings
panel, tutorial hints on the first level, waves → results → unlock → map,
game over, locked levels, revive, contact respawn with blast and
invulnerability, spike death respawning on safe ground), real shipped level 1
played wave by wave (win + unlock), arcade
Target Rush (lobby, scoring, chain break, time up, slimes, walled arenas),
Teamshot (shared rules, pass chain, life pool, ranks, ruleset data, lobby
row), lab sandbox (and its arena gates).

## Visual check (stills and clips)
Headless tests do not show pixels. For a UI or art change, capture stills or a
short clip from the real game window with the dev capture tool and view them:

```bash
bash tools/dev/capture.sh still login scene=campaign start=0 bot=0 seconds=1.2 stills=0.8 out=docs/media/campaign/ui
bash tools/dev/capture.sh still world-map scene=campaign map=1 start=0 bot=0 seconds=1.2 stills=0.8 out=docs/media/campaign/ui
bash tools/dev/capture.sh still tutorial scene=campaign start=1 level=0 bot=0 seconds=2.4 stills=1.8 out=docs/media/campaign/ui
bash tools/dev/capture.sh still aim scene=campaign start=1 level=0 bot=0 aimpose=1 seconds=1.8 stills=1.2 out=docs/media/campaign
bash tools/dev/capture.sh still level1 scene=campaign level=0 mode=0 players=2 seconds=6.5 stills=1.6,3.4,6.0 out=docs/media/campaign
bash tools/dev/capture.sh clip campaign-level1 scene=campaign level=0 mode=0 players=2 seconds=240 seed=7 stop_on_win=1 out=docs/media/clips
```

Keys: `scene=campaign|arcade|lab`, `start=0|1`, `bot=0|1`, `assist=0|1`,
`cheat=0|1` (bot teleports a player stuck for 1.2 s to the next waypoint of
its valid route), `map=1|2` (stay on the world map; 2 opens the landmark's
settings panel), `aimpose=1` (hold a ball and aim up-right with P1),
`aim=SECONDS`, `level`, `mode`, `unlock=1`, `players`, `seconds`, `stills=t1,t2`,
`seed=N`, `tour=0|1`, `stop_on_win=0|1`, `sweep=0|1` (verification only:
defeats each monster 2.5 s after it leaves its portal, to walk every wave and
the level chain), `debug=0|1`, `out`. `tools/dev/bot-pilot.gd` (route planner
in `tools/dev/bot-nav.gd`: BFS over the same wrapping 2 × 2 air graph the
arena gate checks) plays with the same inputs as a person (2-button setup:
JUMP, and DASH holds to aim then releases to throw): it walks, jumps, catches
by dashing through the ball, kicks with its body, carries, aims and throws; it
never moves the ball or removes monsters. `assist=1` and `cheat=1` are off by default; keep them off for
recordings so hits and respawns are real (see
`docs/media/clips/campaign-level1.mp4`).
**Import before you capture:** after regenerating art or adding classes, run
`../engines/godot-v4.8.exe --headless --path . --import` first. The running
game samples the imported texture; a stale import (for example after the
player sheet grew from one row to four) blanks the new sprite rows in stills
and clips without any error.
Keep the best still or clip for every major change in `docs/media/<area>/` (10
entries per folder at most). In the report, say which screens you looked at
and which you did not.

## Not covered automatically
- Physical gamepads and real key presses through the OS.
- Frame pacing on real hardware and audio through real speakers.

## Bug report style
State the command, what you expected, what you saw (exact failure line), and
the smallest reproduction. Fix the cause; never skip or weaken a test to get a
green run.
