"""World map terrain atlas: an 8x8 sheet of 32px tiles.

Tiles 0..39 are four per biome (three ground variants + one shore tile);
40..47 are water tiles (deep variants, shallow, shore foam, abyss). Index =
row * 8 + col, so the game can rebuild the atlas coordinates directly.
"""
import random

from raster import Image, with_alpha
from uikit import _Image, _mix
from .layout import ATLAS_COLS, BIOMES, TILE

DEEP = [(20, 50, 100), (16, 42, 90), (24, 58, 112), (10, 30, 72)]
SHALLOW = [(46, 118, 152), (54, 130, 162)]
FOAM = (110, 180, 196)


def _ground_tile(b, variant):
    base, dark, light, accent, _shore, pattern = BIOMES[b]
    img = _Image(TILE, TILE)
    img.fill_rect(0, 0, TILE, TILE, base)
    rng = random.Random(101 + b * 37 + variant)
    for _ in range(18):
        img.set(rng.randrange(TILE), rng.randrange(TILE), dark if rng.random() < 0.55 else light)
    if variant == 1:
        img.ellipse(rng.randrange(6, 26), rng.randrange(6, 26), rng.randrange(3, 6), rng.randrange(2, 4), with_alpha(dark, 150), blend=True)
    if pattern == "tuft":
        for _ in range(1 + variant * 2):
            gx, gy = rng.randrange(3, 26), rng.randrange(5, 28)
            img.fill_rect(gx, gy, 2, 3, light); img.set(gx + 1, gy - 1, accent); img.set(gx, gy + 2, dark)
    elif pattern == "glint":
        for _ in range(1 + variant):
            gx, gy = rng.randrange(4, 26), rng.randrange(6, 27)
            img.fill_rect(gx, gy, 2, 4, accent); img.set(gx, gy, (255, 255, 255)); img.set(gx + 2, gy + 1, dark)
    elif pattern in ("stone", "rivet"):
        y = 6 + variant * 7
        img.hline(2, y, 12, dark); img.vline(14, y, 5, dark); img.hline(2, y + 5, 12, light)
        if pattern == "rivet":
            img.fill_rect(4, y + 2, 2, 2, accent); img.fill_rect(18, y + 2, 2, 2, accent)
    elif pattern == "ripple":
        gx, gy = rng.randrange(3, 20), rng.randrange(6, 26)
        img.fill_rect(gx, gy, 6, 2, accent); img.fill_rect(gx + 2, gy + 3, 5, 2, light); img.set(gx, gy + 5, dark)
    else:
        img.hline(0, 15, TILE, dark); img.vline(15, 0, TILE, dark)
        gx, gy = rng.randrange(3, 25), rng.randrange(3, 25)
        img.fill_rect(gx, gy, 3, 2, accent); img.set(gx + 1, gy, (255, 255, 255))
    return img

def _shore_tile(b):
    base, dark, light, accent, shore, _pattern = BIOMES[b]
    img = _Image(TILE, TILE)
    img.fill_rect(0, 0, TILE, TILE, shore)
    rng = random.Random(211 + b * 19)
    for _ in range(22):
        img.set(rng.randrange(TILE), rng.randrange(TILE), _mix(shore, base, 0.35) if rng.random() < 0.6 else light)
    for _ in range(4):
        x, y = rng.randrange(2, 28), rng.randrange(2, 28)
        img.fill_rect(x, y, 2, 2, dark)
    if b == 5:
        img.hline(0, 10, TILE, dark); img.hline(0, 22, TILE, _mix(shore, (90, 64, 40), 0.5))
    elif b == 6:
        for gx in (0, 16):
            img.hline(gx, 8, 14, dark); img.hline(gx, 24, 14, light)
        img.vline(8, 0, TILE, dark); img.vline(24, 0, TILE, light)
    elif b == 8:
        img.hline(0, 15, TILE, dark); img.vline(15, 0, TILE, light); img.fill_rect(5, 5, 2, 2, accent)
    return img

def _water_tile(idx):
    base, light, waves = ((DEEP[3], (36, 72, 126), 2) if idx >= 47 else (FOAM, (226, 246, 250), 6) if idx >= 45
                         else (SHALLOW[idx - 43], (150, 212, 222), 4) if idx >= 43 else (DEEP[idx - 40], (60, 112, 168), 3))
    img, rng = _Image(TILE, TILE), random.Random(801 + idx)
    img.fill_rect(0, 0, TILE, TILE, base)
    for _ in range(waves):
        y, x, ln = rng.randrange(2, 29), rng.randrange(0, 20), rng.randrange(5, 12)
        img.fill_rect(x, y, ln, 1, light); img.set(x + ln, y, _mix(base, (6, 18, 40), 0.55))
        if idx >= 45:
            img.set(x, y - 1, light); img.fill_rect(x + 1, y + 2, ln - 3, 1, (222, 244, 248))
    return img

def make_tiles():
    sheet = Image(ATLAS_COLS * TILE, ATLAS_COLS * TILE)
    cells = []
    for b in range(len(BIOMES)):
        cells.extend(_ground_tile(b, v) for v in range(3))
        cells.append(_shore_tile(b))
    cells.extend(_water_tile(idx) for idx in range(40, 48))
    for i, cell in enumerate(cells):
        sheet.blit(cell, (i % ATLAS_COLS) * TILE, (i // ATLAS_COLS) * TILE, blend=False)
    return sheet
