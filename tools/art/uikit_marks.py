"""Shared Give & Go marks: the ball seal, the twin-chevron pass mark and the
finish-line band.

The series language is "Pass Ticket": hard pixel graphics built from two
emblems and two edge patterns, all pure white (tinted at runtime) with ink
details:
- burst(): the ball seal, a bottle-cap badge with rivets and dither shading
  (replaces the old spiky star behind titles)
- pass_loop(): the pass mark, two bold chevrons with an ink pinstripe, a
  speed trail and a diamond notch, passing a ball toward each other
- finish_band(): the simple finish-line band, two plain checker rows between
  ink rules (the old simple look the series keeps); tops and bottoms of menus,
  HUDs and the loading screen
"""
import math

from raster import Image

DARK = (5, 6, 14, 242)
WHITE = (255, 255, 255, 255)
CLEAR = (255, 255, 255, 0)
BAND_W, BAND_H = 1280, 24


def _polygon(img, points, col):
    """Fills a polygon (even-odd rule) with one colour."""
    def inside(px, py):
        hit = False
        j = len(points) - 1
        for i in range(len(points)):
            xi, yi = points[i]
            xj, yj = points[j]
            if ((yi > py) != (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi + 1e-12) + xi):
                hit = not hit
            j = i
        return hit
    for y in range(img.h):
        for x in range(img.w):
            if inside(x + 0.5, y + 0.5):
                img.set(x, y, col)


def _ink_ring(img, edge=1):
    """Wraps every opaque pixel cluster in a hard ink outline."""
    marks = []
    for y in range(img.h):
        for x in range(img.w):
            if img.get(x, y)[3] != 0:
                continue
            near = False
            for r in range(1, edge + 1):
                for dx, dy in ((-r, 0), (r, 0), (0, -r), (0, r)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < img.w and 0 <= ny < img.h and img.get(nx, ny)[3] != 0:
                        near = True
                        break
                if near:
                    break
            if near:
                marks.append((x, y))
    for x, y in marks:
        img.set(x, y, DARK)


def burst():
    """The ball seal (pure white with ink outline, tinted at runtime).

    A bold bottle-cap badge: hard white disc, ink rim, ring of rivets, dither
    crescent shading and a centre ball dot. Replaces the old eight-point spike
    star behind titles.
    """
    img = Image(64, 64)
    cx = cy = 31.5
    for y in range(64):
        for x in range(64):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d = math.hypot(dx, dy)
            if d > 26.5:
                continue
            col = WHITE
            if 18.0 <= d <= 20.0:
                col = DARK
            elif 10.0 < d < 17.0 and dx > 0.0 and dy > 0.0 and (x + y) % 2 == 0:
                col = DARK
            elif d <= 4.5:
                col = DARK
            img.set(x, y, col)
    for i in range(8):
        ang = i * math.tau / 8.0 + math.pi / 8.0
        bx = int(round(cx + math.cos(ang) * 23.2 - 0.5))
        by = int(round(cy + math.sin(ang) * 23.2 - 0.5))
        for ox, oy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            if 0 <= bx + ox < 64 and 0 <= by + oy < 64:
                img.set(bx + ox, by + oy, DARK)
    _ink_ring(img, 1)
    return img


def pass_loop():
    """The pass mark (pure white with ink outline, tinted at runtime).

    Two bold chevrons (>>) with a decorative ink pinstripe along each arm, a
    cut diamond notch at the tip and two speed dots trailing the first chevron.
    Flip it on the right side so both marks point at the middle of the screen.
    """
    img = Image(64, 64)
    for y in range(64):
        for x in range(64):
            px, py = x + 0.5, y + 0.5
            hit = False
            groove = False
            for cx in (20.0, 42.0):
                dx = (cx + 14.0) - px
                if 0.0 <= dx <= 28.0:
                    d = abs(abs(py - 32.0) - dx * 0.95)
                    if d <= 6.4:
                        hit = True
                    if 2.2 <= d <= 3.6:
                        groove = True
            if hit:
                img.set(x, y, DARK if groove else WHITE)
    # Speed trail: two round dots trailing the first chevron.
    for cx, cr in ((5.0, 1.8), (10.5, 2.4)):
        for y in range(64):
            for x in range(64):
                if (x + 0.5 - cx) ** 2 + (y + 0.5 - 32.0) ** 2 <= cr * cr:
                    img.set(x, y, WHITE)
    # Diamond notch cut into the inner bend of each chevron.
    for cx in (20.0, 42.0):
        tip = int(round(cx + 14.0 - 6.4 / 0.95))
        for dy in range(-1, 2):
            for dx in range(-1, 2):
                if abs(dx) + abs(dy) <= 1:
                    img.set(tip + dx - 1, 32 + dy, DARK)
    _ink_ring(img, 1)
    return img


def finish_band():
    """The simple finish-line band: two plain checker rows between ink rules,
    1280 x 24, pure white checks on transparent so the backdrop shows through.
    Tinted at runtime; flip it for the bottom edge."""
    img = Image(BAND_W, BAND_H)
    for y in range(BAND_H):
        img.hline(0, y, BAND_W, CLEAR)
    # Ink rules framing the checker rows.
    for y in (0, 1, BAND_H - 2, BAND_H - 1):
        img.hline(0, y, BAND_W, DARK)
    # Two clean rows of 8 x 10 px checks (the old simple finish line).
    for row in range(2):
        for x in range(BAND_W):
            block = (x // 8) % 2
            if block == row:
                img.fill_rect(x, 2 + row * 10, 1, 10, WHITE)
    return img
