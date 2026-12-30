#!/usr/bin/env python3
"""Generates the engine's shared pixel art and sound effects into this repo.

Pure standard library (no Pillow, no numpy). Run from the engine folder:

    python tools/generate-assets.py                  # everything
    python tools/generate-assets.py sprites audio    # only these areas
    python tools/generate-assets.py themes=duel-court

Areas: sprites (players crew sheet, ball, monsters, shadows, pickup icons and
FX), themes (the reference arena theme; game themes live in the games' own art
packages), ui (nine-patch panels, buttons, keycap, icons) and audio (27 OGG
clips; needs ffmpeg on PATH for encoding). Every writer is idempotent: files
whose bytes did not change are left untouched.

Shared building blocks live in tools/art/: raster.py (canvas + PNG writer),
sprites.py, crew/ (the 12 shared Give & Go player avatars: paint helpers,
roster and the 15-frame animation sheet), theme_kit.py + arenas.py (theme
builder any game registers its palettes and painters with), uikit.py and
audio.py. World map, arcade target and Kickback themes live in the Kickback!
repo; kitchen themes and foodball sheets live in the Foodball repo.
"""
import os
import sys

# Never write __pycache__ next to the art modules: folders are capped at 10
# entries by lint-structure.py and bytecode noise breaks that.
sys.dont_write_bytecode = True

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "art"))

import arenas  # noqa: E402
import audio  # noqa: E402
import sprites  # noqa: E402
import uikit  # noqa: E402

AREAS = ("sprites", "themes", "ui", "audio")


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
    arenas.register_reference()
    if "sprites" in areas:
        print("sprites: %s" % sprites.write_all(ROOT))
    if "themes" in areas:
        themes = arenas.write_all(ROOT, "modules/arenas/themes", theme_names)
        print("themes:  %s" % ", ".join(themes))
    if "ui" in areas:
        print("ui:      %s files" % uikit.write_all(ROOT))
    if "audio" in areas:
        total, written = audio.write_all(ROOT)
        print("audio:   %d clips (%d rewritten, %d unchanged)" % (total, written, total - written))


if __name__ == "__main__":
    main()
