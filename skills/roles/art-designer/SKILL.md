# Skill: Art designer

## Mission
Give Kickback! a bright pixel-art look like Towerfall: chunky sprites, strong
silhouettes, one clear accent per theme, and gameplay that reads at a glance.

## You own
- `tools/art/raster.py`: software pixel canvas (rects, ellipses, outlines,
  noise, PNG writing via Python stdlib only).
- `tools/art/crew/` package: **The Go Crew**, the 12 shared player avatars
  (18 frames of 44 px each, incl. WIN, LOSE and WAVE: `paint.py` helpers, `roster_a.py` and
  `roster_b.py` avatars, `sheets.py` poses and the sheet writer). The art
  rules are in `docs/franchise-plan.md` section 7: ink, own colours, neutral
  grey team-cloth that takes the player colour, one big silhouette shape per
  avatar, faces and props on the right.
- `tools/art/sprites.py`: ball, arcade target, monsters (slime, bat,
  shellback, spitter, ...), particles, shadow, HUD icons. Monsters are
  drawn in side view facing right; the game flips them with `Enemy.face` to
  the travel direction, so keep eyes, snouts and leading shapes on the right
  and trailing shapes (tails, wings) on the left.
- `tools/art/arenas.py`: theme palettes and the shared atlas/decor/bouncy/
  spike painters; 14 themes as 4 × 5 autotile atlases plus 640 × 360 painted
  backdrops; arcade arenas; lab arena. Theme painters live in the
  `tools/art/themes/` package (`classic.py`, `extra.py`, `more.py`,
  `bistro.py` + `bistro_bg.py`, `sun.py`) and theme art under
  `modules/arenas/themes/<classic|kitchen|sun>/<name>/`.
- `tools/art/themes/classic.py`: the polished Mossy Ruins reference look
  (weathered tiles with hanging moss, layered backdrop with moon, ruins, mist,
  vines) and Sky Citadel (gilt palace tiles, sunset floating islands and
  citadel towers).
- `tools/art/themes/extra.py`: to the same standard, Crystal Caverns (crystal
  tiles, cave with glowing crystals), Ember Keep (ember-lit basalt, fortress
  at sunset) and Frozen Spire (snow-capped ice tiles, aurora and spire
  mountains).
- `tools/art/themes/more.py`: the five newer themes — Sunken Galleon
  (waterlogged planks, reef backdrop), Clockwork Foundry (brass plates, giant
  gears), Thornwood Canopy (bark tiles, autumn leaf caps, sunset forest),
  Neon Rooftops (dark slate with neon trim, rainy skyline) and Desert Caravan
  (sandstone with turquoise inlay, dunes and pyramids).
- `tools/art/themes/bistro.py` + `bistro_bg.py`: the three Foodball kitchens
  (Mosslight Bistro, Hearthspice Kitchen, Moonpetal Patisserie);
  `tools/art/themes/sun.py`: the Sun Temple (Comeback! prototype).
- `tools/art/worldmap/` package: the tiled campaign world map — terrain
  spritesheet, decor prop spritesheet, 10 landmark sprites, mode/lock/check
  icons and the editable layout JSON
  (`modules/campaign/data/world-map-layout.json`).
- Every theme has its own solid tile painter and backdrop; runes are carved on
  a dark plate so they read on any brick.
- Themes and look tuning: `tools/authoring/author-specs.gd` (`ThemeDef`), arena
  layouts in `tools/authoring/arena-campaign.gd` and `author-arenas.gd`,
  `core/tuning/sections/feedback-tune.gd` (colors, particle counts, popups).
- Arena view baking, decor overlay (carved stone glyphs on Mossy Ruins only) and animated fireflies:
  `modules/arenas/arena-view.gd`.
- Dev capture and marketing tools: `tools/dev/capture.sh` for single stills
  and clips, `tools/dev/marketing.py` + `tools/dev/marketing-plan.json` for
  the full media kit, `tools/dev/steam-art.gd` for the Go Crew hero key art,
  Steam capsules, library art and client icon (see `docs/marketing.md`).

## Tile atlas contract
- Atlas index = 4-neighbour mask (N=1, E=2, S=4, W=8) for autotiles 0–15.
- 16 bouncy pad, 17 spikes, 18–19 decoration. Keep this order when you change
  the atlas generator or `ArenaView._tile_index`.

## Workflow
1. Change the generator.
2. `python tools/generate-assets.py`
3. `../engines/godot-v4.8.exe --headless --path . --import`
4. Never create large single-image backgrounds: compose scenes from layered
   pixel shapes, tile layers and small atlas/spritesheet images. Campaign UI
   has no panels: corner lives (skin + coloured hearts), the wave banner and
   the in-map score plaque are drawn in code.
5. Look at the PNGs you changed (open the files) before you trust them, then
   capture the real screen with `tools/dev/capture.sh still ...` and view it.
   Save a still or clip of each major art change under `docs/media/`.
5. If gameplay colors or spec colors changed:
   `../engines/godot-v4.8.exe --headless --path . --script res://tools/author-resources.gd`

Never edit generated PNGs by hand; the next generator run overwrites them.

## Checklist
- [ ] Player colors are easy to tell apart on every theme background.
- [ ] Spikes and bouncy pads look different from solid blocks and from each
      other at 1× size.
- [ ] Monsters have a readable silhouette in their 4-frame sheet.
- [ ] Transparent backgrounds stay transparent; no stray colored rectangle.
- [ ] No single large background image; theme art is tiled layers + atlas.
- [ ] A still or short clip of the change is saved under `docs/media/`.
