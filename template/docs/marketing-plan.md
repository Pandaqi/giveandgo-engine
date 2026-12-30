# Marketing plan: Mygame (stub)

Replace every placeholder in this file before the first store page goes live.
The media pipeline itself lives in `tools/dev/marketing.py`; its shot list and
store copy live in `tools/dev/marketing-plan.json` (this document is the plan
behind those two files).

## One-line pitch

`Mygame` is a local-multiplayer Give & Go game for 1–8 players on one screen:
[the give + go hook in one sentence].

## Audience and fantasy

- Who plays it: couch co-op groups, families, party streams.
- The fantasy: [what the players pretend to be].
- Visual identity: Pop Ticket pixel art, The Go Crew avatars, [signature
  biome / look of this game].

## Modes on the menu (from `data/modes.tres`)

| Mode | Players | One-line note |
| --- | --- | --- |
| Mygame | 1–8 | [your main mode] |
| Mygame Teamshot | 1–8 | Shared co-op score attack on this game's ruleset |

## Screenshots, clips and capsules

- Stills: title screen, login screen, one still per mode / arena.
- Clips: one short clip per mode, then `showcase.mp4` as the trailer draft.
- Capsules: `steam-art.gd` draws the key art and every Steam capsule; record
  A/B variants (`--only variants`) and compare click-through.
- Press kit: `python tools/dev/marketing.py --pack` builds the zip.

## Release checklist

- [ ] `tools/dev/marketing-plan.json` rewritten: shots with captions, store
      block (app name, short + long description, features, tags, genres).
- [ ] `python tools/dev/marketing.py` records `docs/media/marketing/`.
- [ ] Still frames viewed at 1280 × 720: avatars, balls and hazards read at a
      glance; one accent colour per arena.
- [ ] Store page copy, capsules and screenshots uploaded; demo build tested.
- [ ] Franchise lockup (Give & Go) sits small above the game logo.
