"""Pixel-art arena themes: 4x5 tile atlas (32px tiles) and a 640x360 backdrop.

Atlas layout: indices 0-15 are solid autotiles (4-neighbour bitmask:
N=1, E=2, S=4, W=8, a set bit means the neighbour is also solid), index 16 is
the bouncy pad, 17 spikes, 18-19 two decor tiles.
"""
import math
import os
import random
import zlib

from themes import bistro, bistro_bg, classic, extra, more, sun
from raster import Image, rgba, with_alpha, mix, shade, darken, lighten

TILE = 32
ATLAS_COLS = 4
ATLAS_ROWS = 5
BG_W, BG_H = 640, 360

THEMES = {
    "mossy-ruins": {
        "base": rgba(96, 112, 102), "shade": rgba(62, 80, 82), "light": rgba(152, 168, 144), "mortar": rgba(34, 46, 54),
        "cap": rgba(104, 174, 86), "cap_hi": rgba(186, 238, 128), "cap_bump": rgba(72, 140, 72),
        "side": rgba(82, 98, 94), "bottom": rgba(36, 48, 58), "outline": rgba(16, 24, 32),
        "bouncy": rgba(255, 196, 66), "accent": rgba(255, 214, 92),
        "sky_top": rgba(18, 40, 48), "sky_bottom": rgba(46, 88, 80),
        "layers": [(rgba(28, 58, 60), 250, 40, 130, 46), (rgba(42, 80, 74), 300, 30, 95, 34), (rgba(58, 100, 86), 336, 12, 46, 60)],
        "sparkle": rgba(214, 240, 160), "style": "mossy", "decor": "glyph",
    },
    "crystal-caverns": {
        "base": rgba(92, 80, 144), "shade": rgba(62, 52, 112), "light": rgba(148, 132, 208), "mortar": rgba(34, 28, 72),
        "cap": rgba(120, 226, 255), "cap_hi": rgba(206, 248, 255), "cap_bump": rgba(86, 176, 230),
        "side": rgba(78, 68, 130), "bottom": rgba(32, 26, 72), "outline": rgba(18, 14, 46),
        "bouncy": rgba(112, 232, 255), "accent": rgba(140, 236, 255),
        "sky_top": rgba(14, 10, 42), "sky_bottom": rgba(46, 30, 98),
        "layers": [(rgba(26, 20, 70), 240, 50, 150, 52), (rgba(38, 30, 92), 300, 26, 90, 38)],
        "sparkle": rgba(150, 236, 255), "style": "crystal",
    },
    "ember-keep": {
        "base": rgba(98, 66, 64), "shade": rgba(64, 42, 48), "light": rgba(146, 100, 84), "mortar": rgba(32, 20, 26),
        "cap": rgba(255, 150, 58), "cap_hi": rgba(255, 214, 120), "cap_bump": rgba(214, 86, 40),
        "side": rgba(84, 56, 56), "bottom": rgba(34, 20, 26), "outline": rgba(18, 10, 16),
        "bouncy": rgba(255, 122, 52), "accent": rgba(255, 170, 80),
        "sky_top": rgba(26, 10, 22), "sky_bottom": rgba(104, 38, 30),
        "layers": [(rgba(54, 22, 28), 236, 60, 160, 30), (rgba(82, 32, 30), 296, 34, 100, 44), (rgba(38, 16, 22), 336, 12, 34, 64)],
        "sparkle": rgba(255, 186, 96), "style": "ember",
    },
    "frozen-spire": {
        "base": rgba(120, 152, 186), "shade": rgba(84, 114, 154), "light": rgba(182, 214, 238), "mortar": rgba(54, 78, 118),
        "cap": rgba(232, 246, 255), "cap_hi": rgba(255, 255, 255), "cap_bump": rgba(196, 224, 244),
        "side": rgba(104, 134, 170), "bottom": rgba(54, 78, 118), "outline": rgba(24, 38, 74),
        "bouncy": rgba(140, 224, 255), "accent": rgba(170, 232, 255),
        "sky_top": rgba(12, 24, 58), "sky_bottom": rgba(64, 112, 166),
        "layers": [(rgba(32, 56, 104), 230, 70, 170, 44), (rgba(50, 84, 136), 292, 40, 110, 36), (rgba(206, 228, 248), 336, 10, 30, 70)],
        "sparkle": rgba(240, 250, 255), "style": "frost",
    },
    "sky-citadel": {
        "base": rgba(226, 208, 182), "shade": rgba(186, 162, 138), "light": rgba(250, 240, 218), "mortar": rgba(138, 112, 104),
        "cap": rgba(255, 212, 108), "cap_hi": rgba(255, 244, 190), "cap_bump": rgba(224, 164, 70),
        "side": rgba(204, 182, 158), "bottom": rgba(134, 108, 104), "outline": rgba(74, 50, 62),
        "bouncy": rgba(255, 214, 96), "accent": rgba(255, 226, 130),
        "sky_top": rgba(46, 66, 148), "sky_bottom": rgba(255, 172, 132),
        "layers": [(rgba(250, 214, 188), 252, 26, 70, 72), (rgba(246, 190, 168), 300, 20, 52, 58), (rgba(255, 232, 210), 336, 10, 26, 84)],
        "sparkle": rgba(255, 246, 208), "style": "sky",
    },
    "sunken-galleon": {
        "base": rgba(86, 116, 112), "shade": rgba(44, 72, 78), "light": rgba(146, 172, 158), "mortar": rgba(20, 34, 42),
        "cap": rgba(64, 168, 152), "cap_hi": rgba(168, 240, 216), "cap_bump": rgba(38, 118, 112),
        "side": rgba(66, 94, 96), "bottom": rgba(24, 40, 50), "outline": rgba(10, 20, 30),
        "bouncy": rgba(96, 226, 214), "accent": rgba(126, 236, 218),
        "sky_top": rgba(6, 28, 46), "sky_bottom": rgba(22, 84, 92), "layers": [],
        "sparkle": rgba(170, 240, 236), "style": "galleon", "decor": "glyph",
    },
    "clockwork-foundry": {
        "base": rgba(168, 112, 60), "shade": rgba(112, 68, 42), "light": rgba(236, 190, 108), "mortar": rgba(48, 28, 22),
        "cap": rgba(228, 180, 86), "cap_hi": rgba(255, 238, 170), "cap_bump": rgba(172, 116, 52),
        "side": rgba(140, 90, 52), "bottom": rgba(54, 32, 26), "outline": rgba(28, 14, 12),
        "bouncy": rgba(255, 186, 64), "accent": rgba(255, 196, 88),
        "sky_top": rgba(26, 16, 20), "sky_bottom": rgba(96, 54, 36), "layers": [],
        "sparkle": rgba(255, 220, 140), "style": "clockwork", "decor": "glyph",
    },
    "thornwood-canopy": {
        "base": rgba(112, 74, 58), "shade": rgba(72, 44, 44), "light": rgba(176, 122, 84), "mortar": rgba(40, 22, 26),
        "cap": rgba(214, 118, 44), "cap_hi": rgba(255, 198, 92), "cap_bump": rgba(150, 66, 40),
        "side": rgba(92, 58, 50), "bottom": rgba(42, 24, 30), "outline": rgba(24, 12, 18),
        "bouncy": rgba(255, 172, 62), "accent": rgba(255, 186, 84),
        "sky_top": rgba(48, 26, 66), "sky_bottom": rgba(250, 148, 86), "layers": [],
        "sparkle": rgba(255, 226, 160), "style": "canopy", "decor": "glyph",
    },
    "neon-rooftops": {
        "base": rgba(46, 48, 86), "shade": rgba(26, 26, 56), "light": rgba(98, 92, 150), "mortar": rgba(12, 10, 30),
        "cap": rgba(255, 72, 168), "cap_hi": rgba(128, 250, 255), "cap_bump": rgba(150, 60, 190),
        "side": rgba(36, 36, 72), "bottom": rgba(14, 12, 36), "outline": rgba(6, 6, 20),
        "bouncy": rgba(255, 86, 188), "accent": rgba(102, 238, 255),
        "sky_top": rgba(6, 4, 24), "sky_bottom": rgba(46, 26, 96), "layers": [],
        "sparkle": rgba(144, 240, 255), "style": "neon", "decor": "glyph",
    },
    "desert-caravan": {
        "base": rgba(212, 164, 86), "shade": rgba(158, 106, 58), "light": rgba(252, 220, 150), "mortar": rgba(92, 56, 36),
        "cap": rgba(246, 208, 128), "cap_hi": rgba(255, 244, 196), "cap_bump": rgba(206, 150, 76),
        "side": rgba(186, 134, 70), "bottom": rgba(112, 68, 44), "outline": rgba(48, 28, 22),
        "bouncy": rgba(64, 210, 204), "accent": rgba(76, 220, 208),
        "sky_top": rgba(18, 92, 120), "sky_bottom": rgba(255, 178, 112), "layers": [],
        "sparkle": rgba(255, 240, 190), "style": "sandstone", "decor": "glyph",
    },
    "mosslight-bistro": {
        "base": rgba(196, 172, 126), "shade": rgba(136, 112, 82), "light": rgba(240, 226, 186), "mortar": rgba(88, 68, 52),
        "cap": rgba(104, 164, 88), "cap_hi": rgba(184, 232, 128), "cap_bump": rgba(66, 120, 72),
        "side": rgba(164, 140, 100), "bottom": rgba(74, 58, 46), "outline": rgba(40, 30, 26),
        "bouncy": rgba(255, 206, 92), "accent": rgba(255, 228, 144),
        "sky_top": rgba(56, 96, 92), "sky_bottom": rgba(150, 150, 96), "layers": [],
        "sparkle": rgba(255, 244, 190), "style": "bistro-moss", "decor": "moss",
    },
    "hearthspice-kitchen": {
        "base": rgba(182, 104, 70), "shade": rgba(120, 62, 48), "light": rgba(240, 170, 104), "mortar": rgba(66, 34, 30),
        "cap": rgba(126, 168, 88), "cap_hi": rgba(196, 228, 132), "cap_bump": rgba(78, 116, 62),
        "side": rgba(150, 80, 58), "bottom": rgba(60, 32, 28), "outline": rgba(34, 18, 16),
        "bouncy": rgba(255, 152, 68), "accent": rgba(255, 190, 100),
        "sky_top": rgba(34, 22, 28), "sky_bottom": rgba(214, 124, 58), "layers": [],
        "sparkle": rgba(255, 214, 140), "style": "bistro-hearth", "decor": "herb",
    },
    "moonpetal-patisserie": {
        "base": rgba(196, 176, 222), "shade": rgba(134, 112, 178), "light": rgba(244, 230, 250), "mortar": rgba(80, 60, 126),
        "cap": rgba(246, 186, 224), "cap_hi": rgba(255, 234, 248), "cap_bump": rgba(202, 128, 196),
        "side": rgba(164, 144, 200), "bottom": rgba(62, 44, 104), "outline": rgba(32, 22, 64),
        "bouncy": rgba(255, 168, 232), "accent": rgba(255, 206, 244),
        "sky_top": rgba(18, 16, 52), "sky_bottom": rgba(226, 164, 184), "layers": [],
        "sparkle": rgba(255, 232, 250), "style": "bistro-petal", "decor": "petal",
    },
    "sun-temple": {
        "base": rgba(224, 176, 104), "shade": rgba(158, 106, 66), "light": rgba(255, 230, 158), "mortar": rgba(92, 56, 40),
        "cap": rgba(255, 214, 118), "cap_hi": rgba(255, 246, 196), "cap_bump": rgba(206, 142, 68),
        "side": rgba(194, 142, 84), "bottom": rgba(86, 52, 42), "outline": rgba(48, 28, 24),
        "bouncy": rgba(255, 196, 72), "accent": rgba(255, 226, 132),
        "sky_top": rgba(122, 66, 90), "sky_bottom": rgba(255, 224, 150), "layers": [],
        "sparkle": rgba(255, 244, 196), "style": "sun-stone", "decor": "sun",
    },
}

## Theme category folder under modules/arenas/themes (classic is the default).
THEME_GROUPS = {"mosslight-bistro": "kitchen", "hearthspice-kitchen": "kitchen",
                "moonpetal-patisserie": "kitchen", "sun-temple": "sun"}


def theme_group(name):
    return THEME_GROUPS.get(name, "classic")


def _solid_tile(theme, mask, seed):
    style = theme.get("style", "mossy")
    if style == "mossy":
        return classic.mossy_solid_tile(theme, mask, seed)
    if style in more.TILE_STYLES:
        return more.new_solid_tile(theme, mask, seed, style)
    if style in bistro.TILE_STYLES:
        return bistro.new_solid_tile(theme, mask, seed, style)
    if style in sun.TILE_STYLES:
        return sun.new_solid_tile(theme, mask, seed, style)
    return extra.themed_solid_tile(theme, mask, seed, style)


def _old_solid_tile(theme, mask, seed):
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
    decor = theme.get("decor", "coin")
    if decor in bistro.DECORS:
        return bistro.decor_tile(theme, variant, seed)
    if decor in sun.DECORS:
        return sun.decor_tile(theme, variant, seed)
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
    theme = THEMES[theme_name]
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
    theme = THEMES[theme_name]
    if theme_name == "mossy-ruins":
        return classic.mossy_background(theme)
    backdrops = {"crystal-caverns": extra.crystal_background, "ember-keep": extra.ember_background,
                 "frozen-spire": extra.frozen_background, "sky-citadel": classic.sky_background,
                 "sunken-galleon": more.sunken_background, "clockwork-foundry": more.clockwork_background,
                 "thornwood-canopy": more.canopy_background, "neon-rooftops": more.neon_background,
                 "desert-caravan": more.desert_background, "mosslight-bistro": bistro_bg.mosslight_background,
                 "hearthspice-kitchen": bistro_bg.hearth_background, "moonpetal-patisserie": bistro_bg.moon_background,
                 "sun-temple": sun.sun_background}
    if theme_name in backdrops:
        return backdrops[theme_name](theme)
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
            img.set(x - 1, y, with_alpha(sparkle, 90))
            img.set(x + 1, y, with_alpha(sparkle, 90))
            img.set(x, y - 1, with_alpha(sparkle, 90))
            img.set(x, y + 1, with_alpha(sparkle, 90))
    if theme_name == "mossy-ruins":
        img.ellipse(470, 66, 54, 54, with_alpha(rgba(226, 246, 200), 46))
        img.ellipse(470, 66, 34, 34, with_alpha(rgba(240, 255, 214), 70))
        for x0 in (120, 330, 520):
            for i in range(90):
                img.blend(x0 + i * 2, 70 + i - 40, with_alpha(rgba(230, 250, 200), 9))
                img.blend(x0 + i * 2 + 3, 70 + i - 40, with_alpha(rgba(230, 250, 200), 9))
                img.blend(x0 + i * 2 + 6, 70 + i - 40, with_alpha(rgba(230, 250, 200), 9))
    elif theme_name == "crystal-caverns":
        for _ in range(16):
            cx = rng.randrange(20, BG_W - 20)
            base_y = 96 + rng.randrange(0, 60)
            h = rng.randrange(18, 54)
            w = rng.randrange(5, 11)
            col = rgba(88, 196, 236) if rng.random() < 0.5 else rgba(150, 120, 240)
            for i in range(h):
                half = int((i / float(h)) * w)
                img.hline(cx - half, base_y - i, half * 2 + 1, with_alpha(col, 120))
                img.set(cx - half, base_y - i, with_alpha(lighten(col, 70), 170))
        for _ in range(18):
            cx = rng.randrange(10, BG_W - 10)
            base_y = rng.randrange(120, 220)
            h = rng.randrange(14, 40)
            w = rng.randrange(4, 9)
            col = rgba(64, 158, 214)
            for i in range(h):
                half = int((i / float(h)) * w)
                img.hline(cx - half, base_y - i, half * 2 + 1, with_alpha(col, 150))
    elif theme_name == "ember-keep":
        for y in range(120, BG_H):
            t = (y - 120) / float(BG_H - 120)
            img.hline(0, y, BG_W, with_alpha(rgba(255, 96, 36), int(36 * t * t)))
        for _ in range(40):
            x, y = rng.randrange(BG_W), rng.randrange(40, BG_H - 40)
            img.set(x, y, with_alpha(rgba(255, 176, 80), rng.randrange(90, 200)))
    elif theme_name == "frozen-spire":
        for band, (y0, tint) in enumerate(((50, rgba(110, 240, 196)), (84, rgba(130, 190, 255)), (30, rgba(180, 140, 255)))):
            for x in range(BG_W):
                y = int(y0 + 16 * math.sin(x * 0.011 + band * 1.7) + 8 * math.sin(x * 0.027 + band))
                img.fill_rect(x, y, 1, 9, with_alpha(tint, 34))
        img.ellipse(118, 62, 22, 22, rgba(240, 250, 255))
        img.ellipse(124, 56, 18, 18, mix(top, bottom, 0.08))
        for _ in range(70):
            x, y = rng.randrange(BG_W), rng.randrange(20, BG_H - 120)
            img.set(x, y, with_alpha(rgba(255, 255, 255), rng.randrange(120, 230)))
    elif theme_name == "sky-citadel":
        img.ellipse(500, 292, 46, 46, with_alpha(rgba(255, 240, 190), 150))
        img.ellipse(500, 292, 32, 32, rgba(255, 248, 216))
        for cx, cy, rx, ry in ((90, 96, 70, 16), (250, 130, 54, 12), (420, 84, 84, 18), (560, 150, 60, 14), (170, 190, 64, 14)):
            img.ellipse(cx, cy, rx, ry, with_alpha(rgba(255, 226, 214), 96))
            img.ellipse(cx - rx * 0.2, cy - ry * 0.3, rx * 0.6, ry * 0.55, with_alpha(rgba(255, 244, 232), 90))
    outline_col = mix(theme["sky_top"], rgba(0, 0, 0), 0.3)
    for color, base_y, h_min, h_max, col_w in theme["layers"]:
        _draw_layer(img, color, base_y, h_min, h_max, col_w, rng, outline_col)
    if theme_name == "mossy-ruins":
        for _ in range(26):
            x = rng.randrange(BG_W)
            y = rng.randrange(250, BG_H - 30)
            length = rng.randrange(8, 30)
            for i in range(length):
                img.blend(x, y + i, rgba(96, 168, 92, 170))
                if i % 5 == 4:
                    img.blend(x + (1 if (i // 5) % 2 == 0 else -1), y + i, rgba(120, 196, 104, 170))
    if theme_name == "sky-citadel":
        for _ in range(10):
            cx = rng.randrange(40, BG_W - 40)
            cy = rng.randrange(200, 300)
            rx = rng.randrange(24, 52)
            img.ellipse(cx, cy, rx, rx * 0.3, with_alpha(rgba(255, 240, 226), 70))
    return img


def write_all(root, names=None):
    """Writes atlas + background for every theme (or just `names`); returns the names."""
    names = list(THEMES.keys()) if names is None else [n for n in names if n in THEMES]
    for name in names:
        folder = os.path.join(root, "modules", "arenas", "themes", theme_group(name), name)
        build_atlas(name).save(os.path.join(folder, "atlas.png"))
        build_background(name).save(os.path.join(folder, "background.png"))
    return names
