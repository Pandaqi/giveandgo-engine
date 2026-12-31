# Marketing pipeline

Every Give & Go game ships a one-command media kit: stills (1280 × 720, and
optional 1920 × 1080 release stills), gameplay clips, a showcase montage
(16:9 plus vertical and square social crops), a captioned README, the Go Crew
hero key art with every Steam capsule size plus an A/B variant set, the Steam
store text, and a one-command press-kit zip.

```bash
python tools/dev/marketing.py                  # full kit (stills + clips + montage + capsules + variants + store)
python tools/dev/marketing.py --list           # print the plan
python tools/dev/marketing.py --only ui        # one group or shot ids (ui, arenas, clips, capsules, variants, store, hires, <id>, still, clip)
python tools/dev/marketing.py --only capsules  # Steam art (key art, capsules, logo, icons) + store text
python tools/dev/marketing.py --only variants  # A/B capsule test set (key art 1920 x 1080 + main capsule 616 x 353)
python tools/dev/marketing.py --only store     # only the store text (steam-page.md / .json)
python tools/dev/marketing.py --hires          # also capture the selected stills at 1920 x 1080
python tools/dev/marketing.py --only hires     # only the 1920 x 1080 stills
python tools/dev/marketing.py --pack           # zip the existing kit + press release into presskit/<slug>-press-kit.zip
python tools/dev/marketing.py --no-clips       # stills + capsules + store, no montage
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
| `tools/dev/marketing.py` | Runs every shot through `capture.sh`, builds the montage with `ffmpeg`, runs `steam-art.gd` (required art + variants), writes the store text and `README.md`, and packs the press-kit zip |
| `tools/dev/steam-art.gd` | Renders the hero key art, every Steam capsule/library art, logo, page background and client icons: ONE clean real arena still per piece (from `stills=<folder>`, captured with `clean=1` so the real cooks, customers and dishes stay inside the arena world at world scale), integer zoom, no pasted sprites, the game name, short line and players ribbon, plus Pass Ticket finish-line bands, the ball seal and twin-chevron pass mark; `variant=a\|b\|c` renders the A/B test set (Ticket Band, Big Type, Ticket Stub) |
| `tools/dev/capture.sh` / `capture.gd` | Shared still/clip driver (real game scenes, real input hub, demo bot); `hires=1` saves 1920 × 1080 stills |
| `tools/dev/bot-pilot.gd` / `bot-nav.gd` | Demo bot that plays during recordings so clips show real gameplay |

All of these are shared framework files. A new game keeps the same
`marketing.py` and `capture.*` and rewrites only `marketing-plan.json`.

## Plan format

```json
{
  "title": "Kickback! marketing kit",
  "output": "docs/media/marketing",
  "notes": ["posting tips shown in the README"],
  "store": {"app_name": "Kickback!", "short_description": "...", "long_description": "...", "features": [], "tags": [], "genres": []},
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
  (`campaign|arcade|lab|versus|teamshot|login|menu`), `level=0..9`, `mode=0..2`,
  `unlock=1`, `arena=N`, `ruleset=res://...tres`, `kitchen=N`, `map=1|2`,
  `players=1..4`, `start=1|0`, `bot=1|0`,
  `assist=1|0`, `cheat=1|0`, `seconds=`, `stills=`, `seed=`, `tour=1`,
  `stop_on_win=1`, `settings=1`, `tuning=bottom`, `aimpose=1`, `hires=1`,
  `replay=record|<name|path>`, `gif=1`, `webm=1`. Any `GameStage` scene also
  works as `scene=res://modules/<mode>/<scene>.tscn`.
- `caption`: shown in the kit README as the suggested post text.
- `hires` (plan key, optional, default off): `true` makes every full run also
  write the 1920 × 1080 stills; `--hires` turns it on for one run.
- `store` (optional): Steam copy written by `--only store` and the full kit:
  `app_name`, `short_description` (Steam limit 300 chars), `long_description`,
  `features`, `tags`, `genres`, `requirements`, `notes`, and an optional
  `branding` block for the capsule art (`title`, `tagline`, `short` line,
  `players` tag, `sticker`, `footer`; a missing `title` uses the upper-case
  `app_name`, other missing keys keep the Kickback! defaults).
  `marketing.py` also passes the kit's `stills/arenas` folder automatically;
  run the arena stills before `--only capsules` so the art uses current
  gameplay. Capsule art rules: one pretty arena world as the background,
  one or two characters passing a ball, game name plus a short line and
  players ribbon, and nothing else busy. Nothing rotates, sprites use integer
  scales only, the background is scaled by an integer factor and cropped by
  an even offset so everything sits on one crisp pixel grid, and overlapping
  pieces stay readable through ink frames and outlines. The generated
  `store/steam-page.md` and `store/steam-page.json` hold the Steam fields, the
  screenshot list (1280 × 720 and 1920 × 1080) and an asset checklist that
  checks every capsule size, the community icon, the screenshots and the
  trailer; the run exits non-zero when any checklist row is missing or has the
  wrong size.
- `capsules` group: `python tools/dev/marketing.py --only capsules` runs
  `steam-art.gd` (windowed, one SubViewport per size) and then writes the
  store text. Output: `keyart-1920x1080.png`,
  `main-capsule-1232x706.png`, `small-capsule-462x174.png`,
  `header-capsule-460x215.png`, `vertical-capsule-374x448.png`,
  `library-capsule-600x900.png`, `library-hero-3840x1240.png`,
  `library-logo-1280x720.png` (transparent), `page-background-1438x810.png`
  and `client-icon.ico` (16, 32, 48, 64, 256 px PNG entries), plus the
  184 × 184 community icon (written to `store/community-icon-184x184.png`
  so `capsules/` stays at 10 entries).
- `variants` group: `python tools/dev/marketing.py --only variants` renders
  the A/B capsule test set into `capsule-variants/` (so `capsules/` stays at
  10 entries): `keyart-1920x1080-a.png`, `-b.png`, `-c.png` and
  `main-capsule-616x353-a.png`, `-b.png`, `-c.png`. `a` is Ticket Band (the
  shipped layout: low title ticket over the arena floor), `b` is Big Type
  (giant centred title, warm palette) and `c` is Ticket Stub (cream ticket
  strip with ink title, cool palette). The required A caps in `capsules/`
  stay unchanged. `steam-art.gd` takes `variant=a|b|c` and writes the raw key
  art + 616 × 353 main capsule for that variant.

Capture notes:

- `players=2` joins two demo seats (keyboard left + keyboard right; the input
  hub allows one seat per device family, so extra seats are for real pads).
  On `scene=login` the still shows real crew avatars on the joined seats and
  the "press to join" cards on the free seats.
- `assist=1` only keeps players invulnerable so a bot can reach later waves;
  `cheat=1` teleports a stuck bot. Leave both off (`0`) for clean recordings
  when the bot can finish the shot, and use `seed=` for repeatable runs.
- `hires=1` runs the window at 1920 × 1080; the `canvas_items` stretch scales
  the 1280 × 720 canvas up, so the captured frame is a true 1920 × 1080 PNG
  with the same layout. `--hires` adds `hires=1` to every selected still and
  writes it to `stills/hires/<group>/`; the normal 1280 × 720 output stays
  unchanged.
- Never run two Godot captures at the same time; the script runs shots one by
  one for that reason.

## Output layout

```
docs/media/marketing/
  README.md                  generated: tables of files + captions + notes
  stills/ui/*.png            menu, login, map, level panel, tuning, ... (1280 x 720)
  stills/arenas/*.png        one or more gameplay stills per mode/level (1280 x 720)
  stills/hires/ui/*.png      1920 x 1080 release stills of the same shots
  stills/hires/arenas/*.png  1920 x 1080 release stills of the same shots
  clips/*.mp4                one short clip per plan clip
  showcase.mp4               every clip concatenated, 1280 x 720
  showcase-vertical.mp4      the same montage, 1080 x 1920, blurred-fill layout
  showcase-square.mp4        the same montage, 1080 x 1080, blurred-fill layout
  capsules/*.png, *.ico      key art, every Steam capsule size, library art, logo, page bg, icon
  capsule-variants/*.png     A/B test key art and main capsule (a Ticket Band, b Big Type, c Ticket Stub)
  store/steam-page.md        steam upload copy: short/long description, features, tags, checklist
  store/steam-page.json      the same fields as data for scripts or upload tools
  store/community-icon-184x184.png  Steam Community icon
  presskit/<slug>-press-kit.zip     the press kit built by --pack
```

The layout stays inside the folder limit (at most 10 entries per folder):
`stills/` holds only `ui/`, `arenas/` and `hires/` (hires holds `ui/` and
`arenas/`), keep each still folder at 10 stills or fewer, `capsules/` at 10
files or fewer (nine PNGs plus the `.ico`), `capsule-variants/` at 10 files
or fewer, and `docs/media/marketing/` at 10 entries (README, stills, clips,
three showcases, capsules, capsule-variants, store, presskit).

## Press kit (`--pack`)

`python tools/dev/marketing.py --pack` zips the existing kit for press and
store outreach into `presskit/<slug>-press-kit.zip` (for example
`kickback-press-kit.zip`). It needs `store/steam-page.md` and
`capsules/keyart-1920x1080.png` (run `--only capsules` first) and fails with a
clear message when they are missing; optional files are included when they
exist. Inside the zip, every file sits under `<slug>-press-kit/`:

- `press-release.txt` — auto-written from the plan's `store` block: short
  description, long description, feature list, fact sheet and press contact
  placeholder, plus a list of the assets in the kit.
- `capsules/`, `capsule-variants/`, `store/` — all Steam art, A/B variants and
  the store text (markdown + JSON + community icon).
- `stills/` — the 1280 × 720 stills and any `stills/hires/` 1920 × 1080 stills.
- `clips/`, `showcase*.mp4` — every gameplay clip and the 16:9, vertical and
  square showcase trailers that exist.
- `README.md` — the captioned file list, refreshed before zipping so it names
  the press kit too.

`--pack` runs alone (no captures) unless `--only` or `--hires` is also given,
in which case it packs after that work finishes. The kit README, variants
section and press-kit section are refreshed on every run.

## Using the kit

- **Steam page:** `showcase.mp4` is the trailer draft; stills from
  `stills/ui` and `stills/arenas` (or the 1920 × 1080 copies in
  `stills/hires/`) fill the screenshot slots; the files in `capsules/` cover
  the header, small, main, vertical and library capsules, the library hero,
  library logo, page background and client icon; `capsule-variants/` holds the
  A/B test set; read `store/steam-page.md` for the store text and the asset
  checklist, and the README captions for screenshot descriptions. The actual
  Steamworks upload is still a manual step in Steamworks.
- **Social media:** post a single `clips/*.mp4` or a 15–30 s cut of
  `showcase.mp4` with its caption; use the vertical or square montage on
  portrait-first platforms.
- **Press kit:** send `presskit/<slug>-press-kit.zip` (or upload it to a
  press page); it holds the art, stills, trailers, store copy and press
  release in one file.

## For a new game

1. Each game keeps its own `tools/dev/marketing-plan.json` (Kickback!'s plan
   is a full example). Replace `title`, `notes` and `shots` with
   the new game's scenes, arenas and modes.
2. Point the plan at the game's scenes. Any `GameStage` scene can be named
   directly as a path (`"scene": "res://modules/<mode>/<scene>.tscn"`), so most
   games never edit `tools/dev/capture.gd`. Add a short key to its `SCENES` map
   only for UI-only scenes (or a login-like scene with its own hub), and keep the
   file free of game-specific class names so it stays shared. `tools/dev/capture.sh`
   also takes a full `scene=res://...` path on the command line.
3. Rewrite the plan's `store` block for the new game: `marketing.py --only
   capsules` redraws the key art with the new title and checks every Steam
   size; edit `steam-art.gd` title/ribbon strings via the plan (`title`,
   `store`), not by hand.
4. Run `python tools/dev/marketing.py`, view the output, and commit the kit
   under `docs/media/marketing/`. On a release pass add `--hires`,
   `--only variants` and `--pack`.
5. When the capture driver or this script improves in one game, `push` it to
   the framework as usual.
