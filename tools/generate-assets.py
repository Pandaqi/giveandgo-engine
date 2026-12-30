#!/usr/bin/env python3
"""Generates every pixel-art sprite, arena theme and sound effect for the game.

Pure standard library (no Pillow, no numpy). Run from the project root:

    python tools/generate-assets.py                 # everything
    python tools/generate-assets.py sprites audio   # only these areas
    python tools/generate-assets.py themes=mossy-ruins

Areas: sprites, themes (or theme names like themes=mossy-ruins), ui, map,
foodball, audio.
Every writer is idempotent: PNGs and OGGs whose bytes did not change are left
untouched, so running the generator on a clean tree keeps `git status` clean
and only the areas you actually changed produce diffs.

The work is split over tools/art/: raster.py (canvas + PNG writer),
sprites.py (actors, FX and icons), crew/ (the 12 shared Give & Go player
avatars: paint helpers, roster and the 15-frame animation sheet),
arenas.py (tile atlases + backdrops, 4x5 autotile atlas + 640x360 scene per
theme), themes/ (the theme painters: classic.py for the classic regions,
extra.py for Crystal Caverns / Ember Keep / Frozen Spire, more.py for the five
sequel worlds, bistro.py + bistro_bg.py for the cozy kitchen themes
Mosslight Bistro / Hearthspice Kitchen / Moonpetal Patisserie, sun.py for the
Sun Temple), uikit.py (nine-patch UI panels, buttons, keycap, icons),
worldmap/ (the layered tiled campaign world map: terrain atlas, decor props,
landmark sprites, layout JSON and campaign icons; used when modules/campaign
exists), foodball/ (the Foodball dishes, customers, stations and ticket icon
sheets; used when this project has that package) and audio.py (27 OGG clips;
needs ffmpeg on PATH for encoding). All outputs are deterministic.
"""
import os
import sys

# Never write __pycache__ next to the art modules: the tools/art folder is
# capped at 10 entries by lint-structure.py and bytecode noise breaks that.
sys.dont_write_bytecode = True

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "art"))

import arenas  # noqa: E402
import audio  # noqa: E402
import sprites  # noqa: E402
import uikit  # noqa: E402

try:
    import worldmap  # noqa: E402
except ImportError:  # the tiled campaign world map is optional (needs modules/campaign)
    worldmap = None

try:
    import foodball  # noqa: E402
except ImportError:  # the Foodball sheets only exist in the Foodball game project
    foodball = None

AREAS = ("sprites", "themes", "ui", "map", "foodball", "audio")
CAMPAIGN_DIR = os.path.join(ROOT, "modules", "campaign")


def _parse(argv):
    """Returns (areas, theme names or None) from the command line."""
    if not argv:
        return set(AREAS), None
    areas = set()
    themes = None
    for arg in argv:
        if arg.startswith("themes="):
            areas.add("themes")
            names = [n for n in arg.split("=", 1)[1].split(",") if n]
            themes = (themes or []) + names
        elif arg in AREAS:
            areas.add(arg)
        else:
            raise SystemExit("unknown area %r (use: %s)" % (arg, ", ".join(AREAS)))
    return areas, themes


def main():
    areas, theme_names = _parse(sys.argv[1:])
    if "sprites" in areas:
        print("sprites: %s" % sprites.write_all(ROOT))
    if "themes" in areas:
        themes = arenas.write_all(ROOT, theme_names)
        print("themes:  %s" % ", ".join(themes))
    if "ui" in areas:
        print("ui:      %s files" % uikit.write_all(ROOT))
    if "map" in areas:
        if worldmap is not None and os.path.isdir(CAMPAIGN_DIR):
            print("map:     %s files" % worldmap.write_all(ROOT))
        else:
            print("map:     skipped (no modules/campaign world map in this game)")
    if "foodball" in areas:
        if foodball is not None:
            changed = foodball.write_all(ROOT)
            print("foodball: %s" % (", ".join(changed) if changed else "unchanged"))
        else:
            print("foodball: skipped (no modules/foodball art package in this game)")
    if "audio" in areas:
        total, written = audio.write_all(ROOT)
        print("audio:   %d clips (%d rewritten, %d unchanged)" % (total, written, total - written))


if __name__ == "__main__":
    main()
