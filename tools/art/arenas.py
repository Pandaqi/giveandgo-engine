"""Pixel-art arena theme builder: 4x5 tile atlas (32px tiles) and a 640x360 backdrop.

Atlas layout: indices 0-15 are solid autotiles (4-neighbour bitmask:
N=1, E=2, S=4, W=8, a set bit means the neighbour is also solid), index 16 is
the bouncy pad, 17 spikes, 18-19 two decor tiles.

The engine ships no game themes. A game's art package registers its own themes
(theme dict + solid-tile painter + backdrop painter + category folder):

    import arenas
    arenas.register("mossy-ruins", theme, classic.mossy_solid_tile,
                    classic.mossy_background, group="classic")
    arenas.write_all(project_root, "data/themes")

The engine's own reference theme "duel-court" (used by the shared Duel Court
arena) is registered by `register_reference()`.
"""
import os
import random
import zlib

from raster import Image, rgba, with_alpha, mix, darken, lighten

TILE = 32
ATLAS_COLS = 4
ATLAS_ROWS = 5
BG_W, BG_H = 640, 360

## Registered themes: name -> {"theme", "solid", "background", "decor", "group"}.
THEMES = {}

## The engine reference theme for the shared Duel Court arena.
REFERENCE_THEME = "duel-court"
REFERENCE_PALETTE = {
    "base": rgba(112, 100, 148), "shade": rgba(72, 62, 108), "light": rgba(168, 156, 208), "mortar": rgba(40, 34, 68),
    "cap": rgba(255, 196, 86), "cap_hi": rgba(255, 236, 170), "cap_bump": rgba(214, 144, 52),
    "side": rgba(96, 84, 130), "bottom": rgba(40, 34, 68), "outline": rgba(20, 16, 38),
    "bouncy": rgba(255, 186, 70), "accent": rgba(255, 214, 102),
    "sky_top": rgba(22, 18, 48), "sky_bottom": rgba(84, 64, 128),
    "layers": [(rgba(38, 30, 78), 250, 40, 130, 46), (rgba(56, 44, 100), 300, 26, 90, 36), (rgba(84, 66, 132), 336, 12, 40, 60)],
    "sparkle": rgba(255, 236, 170), "style": "reference", "decor": "glyph",
}


def register(name, theme, solid, background=None, group="classic", decor=None):
    """Adds one theme. `solid(theme, mask, seed)` returns a 32x32 tile image;
    `background(theme)` (optional) returns the 640x360 backdrop; `decor`
    (optional) replaces the default decor tile painter."""
    data = dict(theme)
    data["_name"] = name
    THEMES[name] = {"theme": data, "solid": solid, "background": background, "decor": decor, "group": group}


def theme_group(name):
    entry = THEMES.get(name)
    return str(entry["group"]) if entry is not None else ""


def _solid_tile(theme, mask, seed):
    entry = THEMES[theme["_name"]]
    return entry["solid"](theme, mask, seed)


def _reference_solid_tile(theme, mask, seed):
    rng = random.Random(seed)
    img = Image(TILE, TILE)
    base, shade_c, mortar = theme["base"], theme["shade"], theme["mortar"]
    for row in range(2):
        y0 = row * 16
        row_col = base if row == 0 else mix(base, shade_c, 0.22)
        img.fill_rect(0, y0, TILE, 16, row_col)
        img.hline(0, y0, TILE, mix(row_col, theme["light"], 0.55))
        img.hline(0, y0 + 15, TILE, mortar)
        if row == 0:
            img.vline(16, y0, 15, mortar)
        else:
            img.vline(0, y0, 15, mortar)
            img.vline(1, y0 + 1, 13, mix(row_col, theme["light"], 0.3))
    for _ in range(26):
        x, y = rng.randrange(TILE), rng.randrange(TILE)
        c = mix(img.get(x, y), shade_c if rng.random() < 0.6 else theme["light"], 0.35)
        img.set(x, y, c)
    top_open, right_open, bottom_open, left_open = not (mask & 1), not (mask & 2), not (mask & 4), not (mask & 8)
    if top_open:
        img.hline(0, 0, TILE, theme["outline"])
        img.hline(0, 1, TILE, theme["cap_hi"] if mask & 14 else theme["cap"])
        img.fill_rect(0, 2, TILE, 3, theme["cap"])
        for x in range(TILE):
            step = 5 + int(rng.random() * 2.2)
            if 4 <= x and (x % step in (0, 1)):
                img.set(x, 5, theme["cap_bump"])
                if rng.random() < 0.35:
                    img.set(x, 6, theme["cap_bump"])
    if bottom_open:
        img.hline(0, 28, TILE, bottom_mix(theme))
        img.fill_rect(0, 29, TILE, 2, theme["bottom"])
        img.hline(0, 31, TILE, theme["outline"])
    if left_open:
        img.vline(0, 0, TILE, theme["outline"])
        img.vline(1, 1, TILE - 2, mix(theme["side"], theme["light"], 0.35))
        img.vline(2, 2, TILE - 4, theme["side"])
    if right_open:
        img.vline(TILE - 1, 0, TILE, theme["outline"])
        img.vline(TILE - 2, 1, TILE - 2, mix(base, shade_c, 0.7))
        img.vline(TILE - 3, 2, TILE - 4, mix(base, shade_c, 0.4))
    if top_open and left_open:
        img.set(0, 0, (0, 0, 0, 0))
        img.set(1, 0, theme["outline"])
        img.set(0, 1, theme["outline"])
        img.set(1, 1, theme["cap"])
    if top_open and right_open:
        img.set(TILE - 1, 0, (0, 0, 0, 0))
        img.set(TILE - 2, 0, theme["outline"])
        img.set(TILE - 1, 1, theme["outline"])
        img.set(TILE - 2, 1, theme["cap"])
    if bottom_open and left_open:
        img.set(0, TILE - 1, (0, 0, 0, 0))
        img.set(1, TILE - 1, theme["outline"])
        img.set(0, TILE - 2, theme["outline"])
    if bottom_open and right_open:
        img.set(TILE - 1, TILE - 1, (0, 0, 0, 0))
        img.set(TILE - 2, TILE - 1, theme["outline"])
        img.set(TILE - 1, TILE - 2, theme["outline"])
    return img


def bottom_mix(theme):
    return mix(theme["base"], theme["bottom"], 0.6)


def _bouncy_tile(theme):
    img = Image(TILE, TILE)
    pad = theme["bouncy"]
    frame = rgba(52, 56, 82)
    img.fill_rect(0, 0, TILE, TILE, frame)
    img.fill_rect(2, 2, TILE - 4, TILE - 4, rgba(72, 78, 108))
    img.hline(0, 0, TILE, theme["outline"])
    img.vline(0, 0, TILE, theme["outline"])
    img.vline(TILE - 1, 0, TILE, theme["outline"])
    img.hline(0, TILE - 1, TILE, theme["outline"])
    # Signature checker top: two rows of 2x4 pop checks across the pad.
    for row in range(2):
        for col in range(13):
            if (row + col) % 2 == 0:
                img.fill_rect(3 + col * 2, 3 + row * 4, 2, 4, lighten(pad, 55))
            else:
                img.fill_rect(3 + col * 2, 3 + row * 4, 2, 4, darken(pad, 45))
    img.hline(3, 3, TILE - 6, lighten(pad, 70))
    img.hline(3, 10, TILE - 6, darken(pad, 75))
    for cx in (4, 27):
        img.fill_rect(cx, 26, 2, 2, lighten(pad, 30))
    for i in range(4):
        y = 14 + i * 4
        half = 8 - i
        for x in range(16 - half, 16 + half):
            if (x + i) % 2 == 0:
                img.set(x, y, with_alpha(pad, 210 if i < 3 else 150))
    img.hline(4, 11, TILE - 8, rgba(30, 32, 52))
    return img


def _spike_tile(theme):
    img = Image(TILE, TILE)
    metal = rgba(196, 202, 224)
    dark = rgba(116, 122, 152)
    outline_col = rgba(22, 22, 40)
    img.fill_rect(0, 27, TILE, 5, rgba(60, 62, 92))
    img.hline(0, 27, TILE, metal)
    img.hline(0, 31, TILE, outline_col)
    for tip_x, tip_y, half in ((6, 5, 5), (16, 2, 6), (26, 5, 5)):
        for y in range(tip_y, 28):
            t = (y - tip_y) / float(28 - tip_y)
            hw = t * half
            x0 = int(round(tip_x - hw))
            x1 = int(round(tip_x + hw))
            img.hline(x0, y, x1 - x0 + 1, metal if tip_x < 16 or True else dark)
            if x1 > tip_x:
                img.set(x1, y, dark)
            img.set(x0 - 1, y, outline_col)
            img.set(x1 + 1, y, outline_col)
        img.set(tip_x, tip_y, rgba(255, 255, 255))
    img.set(16, 28, theme["accent"])
    img.set(16, 29, theme["accent"])
    return img


def _legacy_decor_tile(theme, variant, seed):
    """Coin-like ring decor kept by themes that have not moved to glyphs yet."""
    img = _solid_tile(theme, 15, seed + 300)
    accent = theme["accent"]
    img.ellipse(16, 16, 13, 13, with_alpha(theme["outline"], 170), blend=True)
    img.ring(16, 16, 11.0, 12.5, with_alpha(accent, 90))
    if variant == 0:
        img.ring(16, 16, 7.0, 9.0, with_alpha(accent, 170))
        img.fill_rect(15, 11, 2, 10, with_alpha(accent, 190))
        img.fill_rect(11, 15, 10, 2, with_alpha(accent, 190))
        img.set(16, 16, (255, 255, 255, 230))
    else:
        for i in range(5):
            half = 4 - i
            img.hline(16 - half, 12 + i, half * 2, accent if i < 2 else darken(accent, 50))
            img.hline(16 - half, 21 - i, half * 2, darken(accent, 30))
        img.set(15, 15, (255, 255, 255, 230))
        img.set(16, 15, (255, 255, 255, 230))
    return img


def _decor_tile(theme, variant, seed):
    decor_fn = THEMES[theme["_name"]]["decor"]
    if decor_fn is not None:
        return decor_fn(theme, variant, seed)
    decor = theme.get("decor", "coin")
    if decor != "glyph":
        return _legacy_decor_tile(theme, variant, seed)
    img = _solid_tile(theme, 15, seed + 300)
    accent = theme["accent"]
    # Engraved stone tablet: a dark recessed plate with a chiselled glyph in a
    # muted accent tone. It reads as an old carving in the block, not a pick-up.
    glyph = mix(accent, theme["base"], 0.32)
    shadow = theme["outline"]
    img.ellipse(16, 16, 12, 12, with_alpha(shadow, 130), blend=True)
    img.ring(16, 16, 10.5, 11.6, with_alpha(mix(shadow, glyph, 0.4), 120), blend=True)
    if variant == 0:
        # eye rune: a carved diamond with a seed of light
        for i in range(6):
            img.set(10 + i, 10 + i, glyph)
            img.set(21 - i, 10 + i, mix(glyph, shadow, 0.35))
            img.set(10 + i, 22 - i, mix(glyph, shadow, 0.45))
            img.set(21 - i, 22 - i, mix(glyph, shadow, 0.25))
        img.fill_rect(14, 14, 5, 5, mix(glyph, shadow, 0.5))
        img.fill_rect(15, 15, 3, 3, glyph)
        img.set(16, 16, mix(accent, (255, 255, 255, 255), 0.35))
    else:
        # old sigil: three carved bars crossed by a stem
        for row_y in (11, 15, 19):
            img.fill_rect(10, row_y, 13, 2, mix(glyph, shadow, 0.5))
            img.hline(10, row_y, 13, glyph)
        img.fill_rect(15, 9, 2, 14, mix(glyph, shadow, 0.35))
        img.fill_rect(16, 15, 1, 2, mix(accent, (255, 255, 255, 255), 0.3))
    return img


def build_atlas(theme_name):
    theme = THEMES[theme_name]["theme"]
    atlas = Image(TILE * ATLAS_COLS, TILE * ATLAS_ROWS)
    for index in range(16):
        tile = _solid_tile(theme, index, (zlib.crc32(theme_name.encode()) + index * 7919) & 0xffff)
        atlas.blit(tile, (index % ATLAS_COLS) * TILE, (index // ATLAS_COLS) * TILE, blend=False)
    for index, tile in enumerate((_bouncy_tile(theme), _spike_tile(theme),
                                 _decor_tile(theme, 0, 1), _decor_tile(theme, 1, 2))):
        slot = 16 + index
        atlas.blit(tile, (slot % ATLAS_COLS) * TILE, (slot // ATLAS_COLS) * TILE, blend=False)
    return atlas


def _draw_layer(img, color, base_y, h_min, h_max, col_w, rng, outline_col=None):
    x = -rng.randrange(0, col_w)
    while x < BG_W:
        height = rng.randrange(h_min, h_max + 1)
        img.fill_rect(x, base_y - height, col_w, height + (BG_H - base_y), color)
        if outline_col is not None:
            img.hline(x, base_y - height, col_w, outline_col)
        x += col_w


def build_background(theme_name):
    entry = THEMES[theme_name]
    theme = entry["theme"]
    if entry["background"] is not None:
        return entry["background"](theme)
    # Generic backdrop for themes without a hand-composed background: a sky
    # gradient, a sparkle field and the silhouette layers of the palette.
    rng = random.Random(theme_name)
    img = Image(BG_W, BG_H)
    top, bottom = theme["sky_top"], theme["sky_bottom"]
    for y in range(BG_H):
        t = y / float(BG_H - 1)
        img.hline(0, y, BG_W, mix(top, bottom, t ** 0.85))
    sparkle = theme["sparkle"]
    for _ in range(110):
        x, y = rng.randrange(BG_W), rng.randrange(0, BG_H - 90)
        twinkle = rng.random() < 0.2
        img.set(x, y, with_alpha(sparkle, 220 if twinkle else rng.randrange(60, 150)))
        if twinkle:
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                img.set(x + ox, y + oy, with_alpha(sparkle, 90))
    outline_col = mix(theme["sky_top"], rgba(0, 0, 0), 0.3)
    for color, base_y, h_min, h_max, col_w in theme.get("layers", []):
        _draw_layer(img, color, base_y, h_min, h_max, col_w, rng, outline_col)
    return img


def write_all(root, base_dir, names=None):
    """Writes atlas + background for every registered theme (or `names`) under
    `root/base_dir[/group]/<name>/`; returns the names."""
    names = list(THEMES.keys()) if names is None else [n for n in names if n in THEMES]
    for name in names:
        parts = [root] + base_dir.split("/")
        group = theme_group(name)
        if group:
            parts.append(group)
        parts.append(name)
        folder = os.path.join(*parts)
        build_atlas(name).save(os.path.join(folder, "atlas.png"))
        build_background(name).save(os.path.join(folder, "background.png"))
    return names


def register_reference():
    """Registers the engine's own reference theme (Duel Court)."""
    register(REFERENCE_THEME, REFERENCE_PALETTE, _reference_solid_tile, None, group="reference")
