# Marketing pipeline

Every Give & Go game ships a one-command media kit: stills, gameplay clips,
a showcase montage (16:9 plus vertical and square social crops) and a
captioned README, all ready for a Steam page, a press kit or social posts.

```bash
python tools/dev/marketing.py                  # full kit (stills + clips + montage)
python tools/dev/marketing.py --list           # print the plan
python tools/dev/marketing.py --only ui        # one group or shot ids (ui, arenas, clips, <id>, still, clip)
python tools/dev/marketing.py --no-clips       # stills only, no montage
python tools/dev/marketing.py --no-montage     # record shots, skip showcase videos
```

The showcase montage is rebuilt when the selection includes at least one clip
(or when no `--only` filter is given). It is always built from every clip file
that exists, so `--only clip-versus-duel` re-records one clip and refreshes the
whole showcase; a stills-only selection such as `--only ui` skips the montage
and finishes in seconds.

It is plain Python 3 (standard library only) and needs the same tools as the
capture helper: a display session for Godot and `ffmpeg` on `PATH`.

## What it is built from

| Piece | Role |
| --- | --- |
| `tools/dev/marketing-plan.json` | The per-game plan: output folder, title, posting notes, and the list of shots |
| `tools/dev/marketing.py` | Runs every shot through `capture.sh`, builds the montage with `ffmpeg`, writes `README.md` |
| `tools/dev/capture.sh` / `capture.gd` | Shared still/clip driver (real game scenes, real input hub, demo bot) |
| `tools/dev/bot-pilot.gd` / `bot-nav.gd` | Demo bot that plays during recordings so clips show real gameplay |

All of these are shared framework files. A new game keeps the same
`marketing.py` and `capture.*` and rewrites only `marketing-plan.json`.

## Plan format

```json
{
  "title": "Kickback! marketing kit",
  "output": "docs/media/marketing",
  "notes": ["posting tips shown in the README"],
  "shots": [
    {"id": "title-screen", "kind": "still", "group": "ui",
     "args": {"scene": "menu", "seconds": "1.6", "players": "1"},
     "caption": "Title screen: ..."},
    {"id": "clip-campaign-ruins", "kind": "clip",
     "args": {"scene": "campaign", "level": "0", "players": "2", "start": "1",
              "bot": "1", "assist": "1", "seconds": "9.0", "seed": "7"},
     "caption": "Co-op campaign in Mossy Ruins: ..."}
  ]
}
```

- `kind`: `still` (1280 × 720 PNG) or `clip` (1280 × 720, 60 fps H.264 MP4).
- `group` (stills): `ui` or `arenas`; clips always go to `clips/`.
- `args`: any key of `tools/dev/capture.gd` (see its header): `scene=`
  (`campaign|arcade|lab|versus|login|menu`), `level=0..9`, `mode=0..2`,
  `unlock=1`, `arena=N`, `map=1|2`, `players=1..4`, `start=1|0`, `bot=1|0`,
  `assist=1|0`, `cheat=1|0`, `seconds=`, `stills=`, `seed=`, `tour=1`,
  `stop_on_win=1`, `settings=1`, `tuning=bottom`, `aimpose=1`.
- `caption`: shown in the kit README as the suggested post text.

Capture notes:

- `players=2` joins two demo seats (keyboard left + keyboard right; the input
  hub allows one seat per device family, so extra seats are for real pads).
  On `scene=login` the still shows real crew avatars on the joined seats and
  the "press to join" cards on the free seats.
- `assist=1` only keeps players invulnerable so a bot can reach later waves;
  `cheat=1` teleports a stuck bot. Leave both off (`0`) for clean recordings
  when the bot can finish the shot, and use `seed=` for repeatable runs.
- Never run two Godot captures at the same time; the script runs shots one by
  one for that reason.

## Output layout

```
docs/media/marketing/
  README.md                  generated: tables of files + captions + notes
  stills/ui/*.png            menu, login, map, level panel, tuning, ...
  stills/arenas/*.png        one or more gameplay stills per mode/level
  clips/*.mp4                one short clip per plan clip
  showcase.mp4               every clip concatenated, 1280 x 720
  showcase-vertical.mp4      the same montage, 1080 x 1920, blurred-fill layout
  showcase-square.mp4        the same montage, 1080 x 1080, blurred-fill layout
```

The layout stays inside the folder limit (at most 10 entries per folder):
keep `stills/ui` and `stills/arenas` at 10 stills or fewer, and clips at 10
or fewer.

Showcase videos: the source clips are concatenated with `ffmpeg`
`concat` (H.264, CRF 20, faststart, no audio). The vertical and square
versions re-run the montage on a blurred, darkened copy of itself as the
background, with the 16:9 clip scaled to the full width and centred: ready
for Shorts, Reels, TikTok and feed posts.

## Using the kit

- **Steam page:** `showcase.mp4` is the trailer draft; stills from
  `stills/ui` and `stills/arenas` fill the screenshot slots; read the README
  captions for the descriptions.
- **Social media:** post a single `clips/*.mp4` or a 15–30 s cut of
  `showcase.mp4` with its caption; use the vertical or square montage on
  portrait-first platforms.
- **Press kit:** the stills, clips, README and the game logo cover the basics.

## For a new game

1. After `sync_framework.py pull`, `tools/dev/marketing-plan.json` holds the
   Kickback! shots as an example. Replace `title`, `notes` and `shots` with
   the new game's scenes, arenas and modes.
2. Point the plan at the game's scenes. Any `GameStage` scene can be named
directly as a path (`"scene": "res://modules/<mode>/<scene>.tscn"`), so most
games never edit `tools/dev/capture.gd`. Add a short key to its `SCENES` map
only for UI-only scenes (or a login-like scene with its own hub), and keep the
file free of game-specific class names so it stays shared. `tools/dev/capture.sh`
also takes a full `scene=res://...` path on the command line.
3. Run `python tools/dev/marketing.py`, view the output, and commit the kit
   under `docs/media/marketing/`.
4. When the capture driver or this script improves in one game, `push` it to
   the framework as usual.
