# Skill: Reviewer

## Mission
Hold the result against the brief and the critique. Name the top gaps; do not
polish what is already done.

## What the review checks
1. **Campaign** — five levels, each with a distinct look and a new monster or
   mechanic; 5–8 waves per level; any mode beats a level to unlock the next.
2. **Lives** — a hit costs a life and starts a short respawn in the same spot
   (safe ground fallback) with a blast and brief invulnerability; wave 1
   starts with the mode's start lives; a later wave never hands out lives:
   it only revives downed players with 1 life at the level spawn; all
   players downed ends the run.
3. **Arenas** — clean, tight 32 × 18 tilemaps with horizontal and vertical
   wrap, gaps and carved decor; rendered tiles match the collision grid.
   HUD has no panels: corner lives with skin and coloured hearts, a wave
   banner, and score only as an in-map plaque on levels that need it.
4. **Movement** — wall cling, wall jump, double jump, air dash. The old feel is
   kept as the classic preset (disables the new moves).
5. **Variety as data** — several balls and monsters defined as Resources; bonus
   gates grant optional score boons.
6. **Hard rules** — no code file over 500 lines, no folder over 10 entries,
   feature-first folders, core/content split that can be packed per mode.
7. **Feel and look** — Towerfall-like pixel art at the Mossy Ruins standard
   for every theme, readable actors/balls/dangers, the Go Crew avatars (own
   colours + team-colour cloth, bold silhouettes) and the Pop Ticket motif
   as fixed in `docs/franchise-plan.md`; shared feedback extracted into
   tuning resources, no hard-coded feedback numbers in directors.
8. **Workflow** — role skills exist and are followed; tests and lint pass;
   every major change leaves a still or short clip in `docs/media/`; commits
   are small and carry no AI/bot attribution footer.

## How to review
- Run every gate yourself: lint, import, tests, boot of the three scenes.
- Read `docs/architecture.md` and spot-check the dependency allow-list.
- Look at the actual screens: capture stills/clips with `tools/dev/capture.sh`
  and view `docs/media/`, not only code.
- Check git status and log: generated files and media are committed, engine
  binaries and `.godot/` are ignored, history is clean batches.

## Report format
- Score per area (spec, design, correctness, quality) with one line why.
- Top gaps, most important first. For each: what is wrong, why it matters, the
  smallest fix. Mark each as "fix now" or "follow-up".
- Do not edit files: hand the report back to the designer and developer.
