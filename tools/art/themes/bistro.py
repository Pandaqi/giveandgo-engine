"""Cozy bistro tile painters: Mosslight Bistro, Hearthspice Kitchen and
Moonpetal Patisserie.

Each theme paints its own weathered masonry (cream plaster with a moss cap,
warm terracotta brick with a herb-sprig cap, pastel tiles with an icing cap
and petals) plus two thematic decor glyphs. Hand-composed backdrops live in
`bistro_bg.py`. Pure standard library; uses only the raster toolkit.
"""
import math
import random

from raster import Image, rgba, with_alpha, mix, darken, lighten
from .more import _finish_edges

TILE = 32
TILE_STYLES = ("bistro-moss", "bistro-hearth", "bistro-petal")
DECORS = ("moss", "herb", "petal")


def _masonry(theme, seed, row_h=16, stagger=True):
    """Two-row weathered block face shared by the bistro themes."""
    rng = random.Random(seed)
    img = Image(TILE, TILE)
    base, shade_c, mortar, light = theme["base"], theme["shade"], theme["mortar"], theme["light"]
    rows = TILE // row_h
    for row in range(rows):
        y0 = row * row_h
        row_col = mix(base, shade_c, 0.07 * row) if row else base
        img.fill_rect(0, y0, TILE, row_h, row_col)
        img.hline(0, y0, TILE, mix(row_col, light, 0.5))
        img.hline(0, y0 + 1, TILE, mix(row_col, light, 0.16))
        img.hline(0, y0 + row_h - 1, TILE, mortar)
        joint = (TILE // 2) if (stagger and row % 2 == 0) else 0
        img.vline(joint, y0, row_h - 1, mortar)
        img.vline((joint + 1) % TILE, y0 + 1, row_h - 3, mix(row_col, light, 0.24))
        if stagger:
            other = (joint + TILE // 2) % TILE
            img.vline(other, y0, row_h - 1, mix(row_col, shade_c, 0.55))
    # weathered face: chipped spots and a couple of hairline cracks
    for _ in range(9):
        px, py = rng.randrange(3, 28), rng.randrange(3, 28)
        img.set(px, py, mix(img.get(px, py), shade_c if rng.random() < 0.55 else light, 0.34))
    for _ in range(2):
        cx, cy = rng.randrange(4, 22), rng.randrange(7, 23)
        img.set(cx, cy, mortar)
        img.set(cx + 1, cy + 1, mortar)
        img.set(cx + 2, cy + 1, mix(mortar, base, 0.5))
    return img, rng


def _moss_tile(theme, mask, seed):
    img, rng = _masonry(theme, seed)
    cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
    # moss creeping into the cracks and along the open sides
    for _ in range(5):
        cx, cy = rng.randrange(3, 27), rng.randrange(9, 27)
        img.fill_rect(cx, cy, rng.randrange(2, 4), 2, mix(img.get(cx, cy), cap_bump, 0.42))
    if not (mask & 1):
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.fill_rect(0, 2, TILE, 3, cap)
        img.hline(0, 4, TILE, cap_bump)
        for x in range(2, 29, 3):
            roll = rng.random()
            if roll < 0.34:
                img.fill_rect(x, 5, 2, 1 + rng.randrange(0, 3), cap_bump)
                img.set(x, 6, cap)
            elif roll < 0.5:
                bloom = (255, 246, 178, 255) if rng.random() < 0.55 else (252, 190, 214, 255)
                img.set(x, 2, bloom)
                img.set(x + 1, 2, cap_hi)
                img.set(x + 1, 3, bloom)
            elif roll < 0.62:
                img.set(x, 1, cap_hi)
        # tiny grass blades poking up on the open top corners
        for ex, dx in ((2, 1), (29, -1)):
            if not (mask & (8 if dx > 0 else 2)):
                img.set(ex, 1, cap_hi)
                img.set(ex + dx, 1, cap)
    for side_open, ex in ((not (mask & 8), 1), (not (mask & 2), TILE - 2)):
        if side_open:
            for y in range(6, 28, 5):
                img.blend(ex, y, with_alpha(cap_bump, 150))
                img.set(ex, y + 1, with_alpha(cap, 200))
    _finish_edges(img, theme, mask)
    return img


def _hearth_tile(theme, mask, seed):
    img, rng = _masonry(theme, seed)
    cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
    # warm soot and ember glints baked into the brick
    for _ in range(5):
        gx, gy = rng.randrange(4, 27), rng.randrange(8, 26)
        img.set(gx, gy, rgba(255, 168, 92) if rng.random() < 0.5 else mix(img.get(gx, gy), theme["shade"], 0.45))
    for _ in range(3):
        fx, fy = rng.randrange(4, 27), rng.randrange(8, 27)
        img.fill_rect(fx, fy, 2, 2, mix(img.get(fx, fy), theme["light"], 0.5))
    if not (mask & 1):
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.fill_rect(0, 2, TILE, 2, cap)
        img.hline(0, 4, TILE, cap_bump)
        # flour dust and a rosemary sprig growing from every few blocks
        for _ in range(5):
            img.set(rng.randrange(2, 30), 5 + rng.randrange(0, 3), (250, 242, 224, 255))
        for sx in range(3, 30, 6):
            if rng.random() < 0.75:
                height = 3 + rng.randrange(0, 3)
                for i in range(height):
                    sy = 3 - i if 3 - i >= 1 else 1
                    img.set(sx, sy, cap_hi if i == height - 1 else cap_bump)
                    if i > 0 and i % 2 == 0:
                        side = 1 if (i // 2) % 2 else -1
                        img.set(sx + side, sy, cap)
                        img.set(sx + side, sy - 1 if sy - 1 >= 1 else 1, cap_hi)
        # a stray amber copper glint
        img.set(rng.randrange(5, 27), 3, theme["accent"])
    for side_open, ex in ((not (mask & 8), 1), (not (mask & 2), TILE - 2)):
        if side_open:
            for y in range(7, 27, 6):
                img.blend(ex, y, with_alpha(cap, 150))
    _finish_edges(img, theme, mask)
    return img


def _petal_tile(theme, mask, seed):
    img, rng = _masonry(theme, seed, stagger=True)
    cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
    # sugar crystals in the tile face
    for _ in range(6):
        sx, sy = rng.randrange(4, 28), rng.randrange(9, 27)
        img.set(sx, sy, with_alpha(theme["light"], 220))
    if not (mask & 1):
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.fill_rect(0, 2, TILE, 2, cap)
        # icing drips: rounded scallops running down the top of the block
        x = 1
        while x < TILE - 1:
            w = rng.randrange(3, 7)
            h = 1 + rng.randrange(0, 4)
            img.fill_rect(x, 4, w, h, cap)
            img.hline(x, 4, w, cap_hi)
            img.set(x + w - 1, 4 + h - 1, cap_bump)
            img.set(x + 1, 3, cap_hi)
            x += w + 1
        img.hline(0, 4, TILE, cap_bump)
        # sprinkles and tiny stars in the icing
        for _ in range(3):
            sx, sy = rng.randrange(2, 29), 2 + rng.randrange(0, 2)
            img.set(sx, sy, (255, 226, 244, 255) if rng.random() < 0.5 else (255, 238, 170, 255))
        if rng.random() < 0.4:
            sx, sy = rng.randrange(4, 27), 3
            img.set(sx - 1, sy, cap_hi)
            img.set(sx + 1, sy, cap_hi)
            img.set(sx, sy - 1, cap_hi)
            img.set(sx, sy + 1, cap_hi)
            img.set(sx, sy, (255, 250, 236, 255))
    for side_open, ex in ((not (mask & 8), 1), (not (mask & 2), TILE - 2)):
        if side_open:
            for y in range(7, 27, 6):
                img.blend(ex, y, with_alpha(cap, 140))
    _finish_edges(img, theme, mask)
    return img


_STYLE_FUNCS = {"bistro-moss": _moss_tile, "bistro-hearth": _hearth_tile, "bistro-petal": _petal_tile}


def new_solid_tile(theme, mask, seed, style=None):
    func = _STYLE_FUNCS[style or theme.get("style", "bistro-moss")]
    return func(theme, mask, seed)


def decor_tile(theme, variant, seed):
    """Thematic decor glyphs: a moss flower, a rosemary sprig or a moonpetal."""
    kind = theme.get("decor", "moss")
    img = new_solid_tile(theme, 15, seed + 300)
    accent = theme["accent"]
    shadow = theme["outline"]
    img.ellipse(16.5, 16.5, 11.5, 11.5, with_alpha(shadow, 64), blend=True)
    if kind == "moss":
        leaf, leaf_dark, leaf_hi = rgba(88, 156, 92), rgba(54, 112, 78), rgba(168, 224, 126)
        for side in (-1, 1):
            cx = 16.5 + side * 5.2
            img.ellipse(cx, 20.5, 4.2, 2.4, leaf_dark, blend=True)
            img.ellipse(cx, 20.0, 3.4, 1.8, leaf)
            img.set(int(cx) - 1, 19, leaf_hi)
            img.set(int(cx) + 1, 20, leaf_hi)
        img.vline(16, 15, 6, leaf_dark)
        if variant == 0:
            bloom, centre = rgba(252, 244, 214), rgba(255, 208, 88)
        else:
            bloom, centre = rgba(252, 196, 220), rgba(255, 226, 130)
        for dx, dy in ((0, -4), (-4, -1), (4, -1), (-3, 3), (3, 3)):
            img.circle(16.5 + dx, 12.5 + dy, 2.6, mix(bloom, theme["base"], 0.18))
            img.circle(16.5 + dx, 12.5 + dy, 1.6, bloom)
        img.circle(16.5, 12.5, 1.9, centre)
        img.set(16, 11, (255, 252, 236, 255))
    elif kind == "herb":
        stem, leaf, leaf_hi = rgba(52, 104, 68), rgba(108, 182, 96), rgba(176, 232, 132)
        for dx in (-1, 1):
            img.line(16, 23, 16 + 7 * dx, 8, stem)
            img.line(17, 23, 17 + 7 * dx, 8, darken(stem, 30))
            for i in range(4):
                t = 0.18 + i * 0.2
                px, py = 16 + 7 * dx * t, 23 - 15 * t
                img.set(int(px) + dx, int(py), leaf)
                img.set(int(px) + dx * 2, int(py) - 1, leaf_hi)
                img.set(int(px) - dx, int(py) - 1, leaf)
                img.set(int(px) - dx * 2, int(py) - 2, leaf)
        img.set(16, 22, accent)
        img.set(17, 23, accent)
        img.set(15, 23, darken(accent, 40))
        for dx, dy in ((-8, 8), (8, -6)):
            img.set(16 + dx, 16 + dy, with_alpha(leaf_hi, 210))
    else:
        petal, petal_dark, heart = rgba(250, 178, 226), rgba(176, 118, 214), rgba(255, 226, 140)
        img.circle(16.5, 16.0, 11.0, with_alpha(rgba(244, 160, 240), 34), blend=True)
        for i in range(5):
            ang = -math.pi / 2.0 + i * (math.tau / 5.0)
            px = 16.5 + math.cos(ang) * 5.4
            py = 16.0 + math.sin(ang) * 5.4
            img.circle(px, py, 3.6, petal_dark, blend=True)
            img.circle(px - 0.4, py - 0.4, 2.9, petal)
            img.set(int(px - 1), int(py - 1), (255, 236, 250, 255))
        img.circle(16.5, 16.0, 2.6, heart)
        img.set(16, 15, (255, 250, 220, 255))
        if variant == 1:
            for sx, sy in ((8, 9), (24, 23)):
                img.set(sx - 1, sy, accent)
                img.set(sx + 1, sy, accent)
                img.set(sx, sy - 1, accent)
                img.set(sx, sy + 1, accent)
                img.set(sx, sy, (255, 250, 236, 255))
    return img
