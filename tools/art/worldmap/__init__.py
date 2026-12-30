"""Layered pixel world map generator for the campaign map screen.

The world is an 80x40 grid of 32px tiles (2560x1280 world pixels). The editable
source is the ASCII biome grid plus anchors in
modules/campaign/data/world-map-layout.json; layout.py resolves it into water,
ground and decor layers, tiles.py / props.py / landmarks.py paint the
spritesheets the game's TileMapLayers and landmark sprites use, and icons.py
paints the campaign mode/lock/check icons.

Outputs (deterministic, pure standard library):
- modules/campaign/art/world-map-tiles.png      8x8 atlas of 32px terrain tiles
- modules/campaign/art/world-map-props.png      8x3 atlas of 32px decor props
- modules/campaign/art/world-map-landmarks.png  10 landmark sprites, 64x64 each
- modules/campaign/data/world-map-layout.json   grid + anchors + resolved layers
- modules/campaign/art/mode_*.png, icon_*.png   campaign UI icons
"""
import os

from .icons import make_icons
from .landmarks import make_landmarks
from .layout import OUT_DIR, _load_layout, _resolve, _save_layout
from .props import make_props
from .tiles import make_tiles


def write_all(root):
    data, layout_path = _load_layout(root)
    data = _resolve(data)
    _save_layout(layout_path, data)
    out = os.path.join(root, OUT_DIR)
    os.makedirs(out, exist_ok=True)
    old_map = os.path.join(out, "world-map.png")
    if os.path.isfile(old_map):
        os.remove(old_map)
    files = {
        "world-map-tiles.png": make_tiles(),
        "world-map-props.png": make_props(),
        "world-map-landmarks.png": make_landmarks(),
    }
    files.update(make_icons())
    for name, image in files.items():
        image.save(os.path.join(out, name))
    return len(files)


def anchors(root="."):
    """Landmark anchors in world pixels, read from the saved layout json."""
    data, _path = _load_layout(root)
    data = _resolve(data)
    return [tuple(px) for px in data["anchors_px"]]
