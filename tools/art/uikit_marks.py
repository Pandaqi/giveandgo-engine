"""Shared Give & Go pop marks: the sharp pop star and the pass loop.

Pure standard library. Drawn from hard pixel polygons so both marks sit on
the pixel grid with no blurry anti-aliasing or rounded petals:
- burst(): sharp eight-point pop star (pure white + ink rim, tinted at runtime)
- pass_loop(): bold circular return arrow, the Give & Go series mark
"""
import math

from raster import Image

DARK = (5, 6, 14, 242)
WHITE = (255, 255, 255, 255)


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
    """Sharp eight-point pop star (pure white with ink outline, tinted at runtime).

    Straight, angular comic spikes on a hard pixel grid: the Give & Go hit mark.
    No rounded petals or cloud bumps.
    """
    img = Image(64, 64)
    points = []
    for i in range(16):
        ang = -math.pi / 2.0 + i * math.tau / 16.0
        radius = 29.0 if i % 2 == 0 else 12.5
        points.append((31.5 + math.cos(ang) * radius, 31.5 + math.sin(ang) * radius))
    _polygon(img, points, WHITE)
    _ink_ring(img, 1)
    return img


def pass_loop():
    """The Give & Go pass loop: one bold circular return arrow (pure white,
    tinted at runtime). The loop is the shared series mark: give the object,
    follow it, get it back. Drawn hard-edged so it sits on the pixel grid."""
    img = Image(48, 48)
    cx, cy = 23.5, 23.5
    gap_half = math.radians(34.0)
    start, end = gap_half, math.tau - gap_half
    r_in, r_out = 12.5, 18.5
    for y in range(48):
        for x in range(48):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            dist = math.hypot(dx, dy)
            if r_in <= dist <= r_out:
                ang = math.atan2(dy, dx) % math.tau
                if start <= ang <= end:
                    img.set(x, y, WHITE)
    # Arrow head at the upper end of the gap, pointing clockwise (down-right).
    ang = -gap_half
    mid = (r_in + r_out) * 0.5
    px, py = cx + math.cos(ang) * mid, cy + math.sin(ang) * mid
    radial = (math.cos(ang), math.sin(ang))
    tangent = (-math.sin(ang), math.cos(ang))
    tip = (px + tangent[0] * 8.5, py + tangent[1] * 8.5)
    base_a = (px + radial[0] * 7.5 - tangent[0] * 1.0, py + radial[1] * 7.5 - tangent[1] * 1.0)
    base_b = (px - radial[0] * 7.5 - tangent[0] * 1.0, py - radial[1] * 7.5 - tangent[1] * 1.0)
    _polygon(img, [tip, base_a, base_b], WHITE)
    _ink_ring(img, 1)
    return img
