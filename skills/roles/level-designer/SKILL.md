# Skill: Level designer

## Mission
Build arenas that are fun to move through and waves that escalate with each
level's new monster or mechanic.

## You own
- Five campaign arenas (32 × 18 tiles, 32 px) that are tight, Towerfall-style
  layouts with clean tile rows, gaps, pads and spikes. The camera zooms 1.25
  so the arena fills the 1280 × 720 screen; carve from a filled half-map and
  mirror it (`ArenaSpec.mirrored`) so the two halves hold the same tiles.
- Wrapping: every campaign and lab arena has **1–3 edge gaps per axis** —
  one is the standard (arena 1 has exactly one side gap and one shaft pair),
  two or three the maximum when a map really needs it (each a 2–4 tile opening
  on both opposite edges, corners walled, one tile of air behind it). A gap
  may be at most 3 tiles deep (`MAX_GAP_DEPTH`): after wrapping in, a 2 × 2
  body must be able to turn out of the lane into open air within that many
  tiles on both edges. Keep them walled by the map shape, not by fences.
- Placement: bouncy pads need 5 tiles of headroom straight up, permanent
  spikes (`^`) leave 2 tiles above them, sit 2+ tiles (Chebyshev) from every
  player spawn and number at most 8 per arena. Use timed spikes (`T`) for
  dynamic hazards; they share one 3.6 s clock (1.8 s out, 0.5 s warning glow).
- Gates: tile-sized (radius 16), centred in one open cell and 80 px from every
  ball spawn; no gates in arena 1, which also has no FLOW.
- Theme choice and look per level (see the art designer).
- Wave lists per level: 5 / 5 / 6 / 6 / 8 waves.
- Spawn points for players, balls, monsters and arcade target spots.
- Gate placement: which gate appears from which wave.
- Arcade arenas (walled, no wrap) and the lab arena (wraps both ways).

## Where it lives
- Campaign arena maps and spawn points: `tools/authoring/arena-campaign.gd`
  (`LEVELS`, one entry per level: 16-column left-half map, spawns, theme,
  `tight`). The lab, Duel Court and arcade arenas live in
  `tools/authoring/author-arenas.gd` (built with `MapBuilder.filled_half` +
  `erase()`, then mirrored).
- All arena gates once: `tools/authoring/arena-gates.gd` (spec, clearance,
  `ArenaRules` from `modules/arenas/arena-rules.gd`,   `ArenaOpenness`, spawn fairness, gate cells, base monster probe and grown 1–2 checks). Draft a layout fast
  with `tools/dev/arena-draft.gd` (same gates; `gates=` for gate cells and
  `monsters=shellback` to probe Shellbacks on every standing cell); report
  saved arenas with `tools/dev/arena-report.gd` (`probe=1` for monster probes).
- Campaign level layout rules that the strict probe taught: platform edges
  need 2+ open tiles on one side before a wall or block; no platform bottom
  2 tiles above the floor over a bottom wrap hole; every platform top and
  floor island between bottom holes is at least 3 tiles wide (Shellbacks turn
  at ledges and a 1–2 tile island traps them).
- Campaign waves, gates, modes and loadouts: `tools/authoring/author-campaign.gd`.
- Generated arenas: `modules/arenas/themes/`, `modules/campaign/levels/*/`,
  `modules/arcade/arenas/*/`, `modules/lab/data/lab-arena.tres`.

Do not hand-edit generated `.tres` files. Edit the authoring script, then run:

```bash
../engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd
```

## Map legend
`#` solid wall, `B` bouncy pad, `^` permanent spikes, `T` timed spikes, `.` empty. Every row must have the
same width as `columns`; `ArenaSpec.validation_errors()` checks it and the tests
check every campaign arena.

## Authoring an arena (start filled, erase blocks)
1. Start from `MapBuilder.filled_half(spec)` — the left half is solid wall.
2. `erase(col, row, width, height)` the rooms, ledges, shafts and the edge
   gaps out of the block. For the horizontal wrap gaps erase the rows from the
   left edge into the middle (the mirror copies them to the right wall); for
   the vertical gaps erase columns from the top edge down to the middle and
   add the matching floor pit (rows 15–17). One gap per axis is the standard;
   a second or third is the maximum for arenas that really need it, and each
   gap must open into clear air within 3 tiles of the wrap on both edges.
   Mirror the half (or let `mirror()` do it) so both halves match; corners
   must stay solid.
3. Leave at least half of the map open, mostly less: open ratio must be
   38–78 %, and at most 62 % for a `tight` arena. Check every pad has 5 tiles
   of air above it and every `^` has 2 tiles above it and sits 2+ tiles from
   player spawns.
4. Every ball spawn must sit in open air and be connected to every other one
   through 2 × 2 air blocks, wrap gaps included.
5. Run authoring (`author-resources.gd`), then `bash tools/check.sh fast`;
   it runs `test_arenas`, which fails on any gate violation. Capture a still
   and look at it before handing over.

## Checklist
- [ ] Level teaches or shows its new monster or idea.
- [ ] Spawn points sit on solid ground or in open air on purpose, never inside
      walls or spikes.
- [ ] Each wave has breathing room: no instant wall of monsters on wave start.
- [ ] Spawn points and patrol spots are reachable; no enemy can sit where no
      ball path or jump can reach it.
- [ ] Campaign levels 4 and 5 place their score plaque cell (`scoreboard` in
      `author-campaign.gd`) in open air; basic levels leave it unset.
- [ ] Bonus gates sit in open air, are tile-sized and grid-aligned (centred in
      their cell) and stay at least 80 px from every ball spawn (`_validate_gates`
      in `author-campaign.gd`). Arena 1 has no gates and no FLOW.
- [ ] Campaign and lab arenas wrap on both axes with 1–3 edge gaps per axis
      (each 2–4 tiles wide, at most 3 tiles deep on both edges; corners
      walled); arcade arenas have zero gaps and do not wrap.
- [ ] Pads have 5+ tiles of headroom, permanent spikes are jumpable and away
      from spawns, timed `T` spikes are used for dynamic hazards.
- [ ] The arena is marked `mirrored` when its right half matches the mirror of
      its left half, and `tight` for a tight, Towerfall-style layout.
- [ ] `bash tools/check.sh fast` passes, including the arena gates
      (`test_arenas`) and the campaign data shape test; `bash tools/check.sh
      full` passes before handing over.
- [ ] Patrol monsters use `EnemySpec` Senses (`aggro_range`, `aggro_height`)
      so they stay predictable and are neither trivially avoidable nor
      impossible.
