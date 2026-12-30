"""Shared building blocks for arena theme painters (used by game art packages).

A game theme module imports these helpers, paints its solid tiles and backdrops,
and registers its themes with `arenas.register(...)`. Pure standard library;
uses only the raster toolkit.
"""
from raster import mix, with_alpha

TILE = 32
BG_W, BG_H = 640, 360


def gradient(img, stops):
    """Fills the image with a vertical multi-stop sky gradient."""
    for y in range(BG_H):
        t = y / float(BG_H - 1)
        col = stops[-1][1]
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                col = mix(c0, c1, (t - t0) / (t1 - t0))
                break
        img.hline(0, y, BG_W, col)


def stars(img, rng, count, max_y, color, big_chance=0.14):
    """Scatters soft alpha stars (some with a tiny cross flare) in the top band."""
    for _ in range(count):
        x, y = rng.randrange(BG_W), rng.randrange(0, max_y)
        a = rng.randrange(40, 170)
        img.blend(x, y, with_alpha(color, a))
        if rng.random() < big_chance:
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                img.blend(x + ox, y + oy, with_alpha(color, a // 3))


def sparkle(img, x, y, color, size=2):
    """Draws one four-point sparkle with a fading cross."""
    img.blend(x, y, with_alpha(color, 235))
    for i in range(1, size + 1):
        img.blend(x - i, y, with_alpha(color, 150 // i))
        img.blend(x + i, y, with_alpha(color, 150 // i))
        img.blend(x, y - i, with_alpha(color, 150 // i))
        img.blend(x, y + i, with_alpha(color, 150 // i))


def finish_edges(img, theme, mask):
    """Shared bottom/left/right/top edge trim for an autotile solid block."""
    top_open, right_open, bottom_open, left_open = not (mask & 1), not (mask & 2), not (mask & 4), not (mask & 8)
    outline = theme["outline"]
    if bottom_open:
        img.hline(0, 29, TILE, mix(theme["base"], theme["bottom"], 0.55))
        img.fill_rect(0, 30, TILE, 2, theme["bottom"])
        img.hline(0, 31, TILE, outline)
    if left_open:
        img.vline(0, 0, TILE, outline)
        img.vline(1, 1, TILE - 2, mix(theme["side"], theme["light"], 0.35))
    if right_open:
        img.vline(TILE - 1, 0, TILE, outline)
        img.vline(TILE - 2, 1, TILE - 2, mix(theme["base"], theme["shade"], 0.65))
    if top_open:
        img.hline(0, 0, TILE, outline)
    corners = ((top_open and left_open, 0, 0, 1, 1), (top_open and right_open, TILE - 1, 0, -1, 1),
               (bottom_open and left_open, 0, TILE - 1, 1, -1), (bottom_open and right_open, TILE - 1, TILE - 1, -1, -1))
    for on, cx, cy, dx, dy in corners:
        if on:
            img.set(cx, cy, (0, 0, 0, 0))
            img.set(cx + dx, cy, outline)
            img.set(cx, cy + dy, outline)
