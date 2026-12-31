# Kickback! Skills

This folder holds the role skills that drive the Kickback! workflow. Each role
owns one kind of decision and hands its result to the next role. The loop is
written down in [pipeline.md](pipeline.md).

A skill is a short, checkable guide. It says what the role looks at, what it
may change, and what it must hand off. It does not repeat the architecture doc;
it points to it.

## Roles

| Role | Folder | Owns |
| --- | --- | --- |
| Game designer | [roles/game-designer/SKILL.md](roles/game-designer/SKILL.md) | Rules, movement feel, modes, boons, scoring |
| Level designer | [roles/level-designer/SKILL.md](roles/level-designer/SKILL.md) | Arenas, waves, spawn points, gate placement |
| Gameplay developer | [roles/gameplay-developer/SKILL.md](roles/gameplay-developer/SKILL.md) | GDScript modules, data resources, authoring tools |
| Art designer | [roles/art-designer/SKILL.md](roles/art-designer/SKILL.md) | Pixel-art generator, themes, readability |
| Sound designer | [roles/sound-designer/SKILL.md](roles/sound-designer/SKILL.md) | Procedural sound effects and mix levels |
| QA engineer | [roles/qa-engineer/SKILL.md](roles/qa-engineer/SKILL.md) | Lint, headless tests, screenshots, regressions |
| Reviewer | [roles/reviewer/SKILL.md](roles/reviewer/SKILL.md) | Audit against the brief, sign-off |

## Using a skill

1. Read the role's `SKILL.md` before you start that kind of work.
2. Do the work inside the bounds the skill gives (files, tools, gates).
3. Run the checks the skill names.
4. Hand off to the next role in the pipeline with a short note: what changed,
   what you checked, what you did not check.

## Hard rules that apply to every role

- **Engine first, engine last.** The engine repo `giveandgo-engine` is a git
  submodule at the root of every game repo (`giveandgo-engine/`), used at
  `res://giveandgo-engine/...`. Before starting work, update it
  (`git submodule update --init --recursive`, `git -C giveandgo-engine pull
  --ff-only`). Shared changes are made inside `giveandgo-engine/`, committed
  and pushed to `Pandaqi/giveandgo-engine`, and the new submodule pointer is
  committed in every game (`git add giveandgo-engine`). Never copy shared
  files into a game folder.
- No code file over 500 lines. No folder with more than 10 entries (files or
  folders). Check with `python tools/lint-structure.py`.
- Feature-first folders: each module under `modules/` owns its scripts, data,
  art and tests. Shared code lives in `core/`.
- Dependencies follow the allow-list in `tools/lint-structure.py`. `core/` never
  references a module. Lower modules never reference higher ones.
- Gameplay numbers live in tuning resources or spec resources, not in code.
- Generated art and audio come from `tools/generate-assets.py` (drawing and
  sound synthesis use the Python standard library only; OGG encoding uses
  ffmpeg). Resources come from `tools/author-resources.gd`. Edit the
  generators, never the generated files by hand. Images are tiled layers and
  small atlases, never large single-image backgrounds; sound clips are OGG,
  never WAV.
- Modes (campaign, arcade, lab) are siblings: they never use each other's
  classes. Only scene paths for guarded navigation may cross modes
  (`NAV_PATHS` in the lint). The shared **Teamshot** mode lives in
  `modules/lobby/teamshot/` (next to Versus); a game authors only its
  `TeamshotRuleset` resource.
- **Media rule:** every major change leaves a still or short clip in
  `docs/media/`, recorded with `tools/dev/capture.sh` (stills, clips, and the
  simple demo bot in `tools/dev/bot-pilot.gd`). The full media kit, Steam
  capsules/key art and store text come from `python tools/dev/marketing.py`
  (`--only capsules`, `--only store` for the Steam parts).
- Commits are small batches with a short sentence that says why, and no AI or
  bot attribution footer.
- Headless tests must stay green:
  `../engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://tools/run-tests.gd`
