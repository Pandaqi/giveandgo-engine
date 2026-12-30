# The role pipeline

Kickback! is built in a circle, not a line. Each role produces something the
next role can check, and the reviewer sends the circle back to design when the
result does not match the brief.

**Start every run with the framework:** update the framework repo next to the
game folders (`git -C ../giveandgo-engine pull --ff-only`) then
`python tools/sync-framework.py status` (pull shared files into the game with
`python tools/sync-framework.py pull --force` if the framework is ahead).
**End every run with the framework:** `python tools/sync-framework.py push`,
confirm `status` is in sync, then `git -C ../giveandgo-engine add -A && git -C
../giveandgo-engine commit -m "..." && git -C ../giveandgo-engine push`.

```
          ┌──────────────┐
          │ 1 Designer   │  rules, feel, fantasy, acceptance notes
          └──────┬───────┘
                 ▼
          ┌──────────────┐
          │ 2 Level     │  arenas, waves, gates, difficulty per mode
          └──────┬───────┘
                 ▼
          ┌──────────────┐
          │ 3 Developer │  modules, data pipeline, tuning resources
          └──────┬───────┘
                 ▼
   ┌─────────────┴──────────────┐
   ▼                            ▼
┌──────────────┐        ┌──────────────┐
│ 4 Art        │        │ 5 Sound      │  look and sound in data + generators
└──────┬───────┘        └──────┬───────┘
       └─────────────┬─────────┘
                     ▼
          ┌──────────────┐
          │ 6 QA         │  lint, headless tests, capture + media check
          └──────┬───────┘
                 ▼
          ┌──────────────┐
          │ 7 Reviewer   │  audit against the brief
          └──────┬───────┘
                 │
       gaps or new ideas ─────────────► back to 1 Designer
```

## Step by step

1. **Designer** writes what the player must feel and do: rules, numbers to aim
   for, failure states, acceptance notes ("a hit costs a life; each new wave
   revives downed players with one life; all players downed ends the run").
2. **Level designer** turns the design into data shapes: which arena, which
   monsters in which wave, where gates sit, which mode scales apply.
3. **Developer** makes it real with typed GDScript, Resources and the authoring
   pipeline. Adds or updates tuning fields instead of magic numbers.
4. **Art designer** and **Sound designer** work in parallel on the generators
   and feedback tuning. They only hand over generated files and data values.
5. **QA engineer** runs the gates: structure lint, the full headless test suite,
   a clean `--import`, and a windowed capture of the changed screen with
   `tools/dev/capture.sh` (still or short clip saved under `docs/media/`).
6. **Reviewer** compares the result with the brief and the original critique,
   scores it, and names the top gaps. Worthwhile gaps go back to step 1.

## Gates per loop

| Gate | Command | Must pass |
| --- | --- | --- |
| Structure lint | `python tools/lint-structure.py` | exit 0 |
| Asset regeneration | `python tools/generate-assets.py` then `--import` | exit 0, no errors |
| Data authoring | `./engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd` | "authoring: all resources saved" |
| Headless tests | `./engines/godot-v4.8.exe --headless --path . --fixed-fps 60 --script res://tools/run-tests.gd` | "0 failed" |
| Boot check | `./engines/godot-v4.8.exe --headless --path . --quit-after 5` | no script errors |
| Dev media | `bash tools/dev/capture.sh still <name> scene=...` | PNG/MP4 saved, viewed, kept in `docs/media/` |

If a gate fails, the role that produced the change fixes it before the loop
goes on. Do not lower a gate to make it pass.

## Handoff note

Keep it short: what changed, which gate commands were run, what could not be
checked (for example physical gamepads), and what the next role should look at.
