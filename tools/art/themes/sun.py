"""Sun Temple theme (Comeback! prototype): golden sandstone tiles with carved
sun reliefs, a sun-disc decor glyph and a sunrise temple courtyard backdrop
grown over with sunflowers and vines. Pure standard library; raster toolkit
and the shared gradient/sparkle helpers only.
"""
import math
import random

from raster import Image, rgba, with_alpha, mix, darken, lighten
from .more import _finish_edges
from .extra import BG_H, BG_W, _gradient, _sparkle

TILE = 32
TILE_STYLES = ("sun-stone",)
DECORS = ("sun",)


def _sun_disc(img, cx, cy, r, body, hi, shade, rays=8, ray_len=3.0):
    for i in range(rays):
        ang = i * math.tau / rays
        x0, y0 = cx + math.cos(ang) * (r + 1.0), cy + math.sin(ang) * (r + 1.0)
        x1, y1 = cx + math.cos(ang) * (r + 1.0 + ray_len), cy + math.sin(ang) * (r + 1.0 + ray_len)
        img.line(x0, y0, x1, y1, body)
    img.circle(cx, cy, r, shade)
    img.circle(cx - 0.5, cy - 0.5, max(r - 1.1, 1.0), body)
    img.circle(cx - r * 0.32, cy - r * 0.32, max(r * 0.4, 1.0), hi)
    img.set(int(cx - r * 0.4), int(cy - r * 0.4), (255, 250, 222, 255))


def _sun_tile(theme, mask, seed):
    rng = random.Random(seed)
    img = Image(TILE, TILE)
    base, shade_c, mortar, light = theme["base"], theme["shade"], theme["mortar"], theme["light"]
    for row in range(2):
        y0 = row * 16
        row_col = mix(base, shade_c, 0.08 if row else 0.0)
        img.fill_rect(0, y0, TILE, 16, row_col)
        img.hline(0, y0, TILE, mix(row_col, light, 0.52))
        img.hline(0, y0 + 1, TILE, mix(row_col, light, 0.2))
        img.hline(0, y0 + 15, TILE, mortar)
        joint = 16 if row == 0 else 0
        img.vline(joint, y0, 15, mortar)
        img.vline((joint + 1) % TILE, y0 + 1, 13, mix(row_col, light, 0.28))
        img.vline((joint + TILE // 2) % TILE, y0, 15, mix(row_col, shade_c, 0.42))
    # sand grains and worn patches
    for _ in range(18):
        px, py = rng.randrange(2, 30), rng.randrange(6, 29)
        img.set(px, py, mix(img.get(px, py), shade_c if rng.random() < 0.55 else light, 0.36))
    # small carved sun reliefs and glyph dashes on the face
    for _ in range(2):
        if rng.random() < 0.6:
            gx, gy = rng.randrange(7, 24), rng.randrange(9, 26)
            _sun_disc(img, gx, gy, 3.0, mix(base, light, 0.55), light, mix(base, shade_c, 0.6), 8, 1.6)
        else:
            gx, gy = rng.randrange(5, 17), rng.randrange(10, 24)
            img.fill_rect(gx, gy, 6, 2, mix(base, shade_c, 0.55))
            img.fill_rect(gx + 2, gy - 3, 2, 3, mix(base, shade_c, 0.55))
            img.fill_rect(gx + 7, gy + 4, 3, 2, mix(base, light, 0.5))
    # golden cap lip with sun-ray notches
    if not (mask & 1):
        cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.fill_rect(0, 2, TILE, 3, cap)
        img.hline(0, 4, TILE, cap_bump)
        for x in range(2, 30, 4):
            if rng.random() < 0.6:
                img.fill_rect(x, 5, 2, 1 + rng.randrange(0, 3), cap_bump)
                img.set(x, 5, cap)
            if (x // 4) % 2 == 0:
                img.set(x, 1, (255, 246, 196, 255))
            else:
                img.set(x + 1, 3, cap_bump)
        for x in range(4, 28, 8):
            img.set(x, 3, (255, 228, 152, 255))
            img.set(x + 1, 3, (255, 228, 152, 255))
    for side_open, ex in ((not (mask & 8), 1), (not (mask & 2), TILE - 2)):
        if side_open:
            for y in range(7, 27, 5):
                img.blend(ex, y, with_alpha(theme["cap_bump"], 150))
    _finish_edges(img, theme, mask)
    return img


def new_solid_tile(theme, mask, seed, style=None):
    return _sun_tile(theme, mask, seed)


def decor_tile(theme, variant, seed):
    """Engraved sun-disc medallion set into the golden block."""
    img = new_solid_tile(theme, 15, seed + 300)
    accent = theme["accent"]
    shadow = theme["outline"]
    img.ellipse(16.5, 16.5, 12.5, 12.5, with_alpha(shadow, 80), blend=True)
    img.circle(16.5, 16.5, 10.5, mix(theme["base"], shadow, 0.45))
    img.circle(16.5, 16.5, 9.5, mix(theme["base"], theme["light"], 0.35))
    if variant == 0:
        _sun_disc(img, 16.5, 16.5, 4.6, accent, (255, 248, 214, 255), mix(theme["base"], shadow, 0.55), 8, 3.2)
        img.circle(16.5, 16.5, 1.8, (255, 244, 196, 255))
    else:
        img.ring(16.5, 16.5, 6.5, 8.2, with_alpha(accent, 200))
        _sun_disc(img, 16.5, 16.5, 3.4, accent, (255, 248, 214, 255), mix(theme["base"], shadow, 0.55), 4, 2.6)
        for sx, sy in ((8, 8), (25, 24)):
            img.set(sx, sy, (255, 250, 222, 255))
    return img


def clamp01(v):
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def _palm(img, x, y, height, lean, col, hi, rng):
    for i in range(height):
        t = i / float(max(height - 1, 1))
        img.fill_rect(int(x + lean * t * t), y - i, 5, 1, mix(col, hi, 0.3 if i % 5 == 0 else 0.0))
        if i % 5 == 0:
            img.set(int(x + lean * t * t) + 1, y - i, hi)
    tx, ty = x + lean, y - height
    for i in range(9):
        ang = math.radians(-172 + i * 20.5)
        ex, ey = tx + math.cos(ang) * 34, ty + math.sin(ang) * 26 + 10
        for k in range(17):
            t = k / 16.0
            fx = tx + (ex - tx) * t
            fy = ty + (ey - ty) * t + t * t * 12
            img.fill_rect(int(fx) - 1, int(fy) - 1, 4, 3, col)
            img.fill_rect(int(fx), int(fy) - 1, 3, 1, hi if k % 2 == 0 else col)
            img.set(int(fx) + 2, int(fy) + 1, mix(col, (0, 0, 0, 255), 0.3))


def _pillar(img, x, top, width, height, base, light, shade, accent):
    img.fill_rect(x, top, width, height, base)
    img.fill_rect(x + 2, top, max(width // 4, 2), height, light)
    img.fill_rect(x + width - 5, top, 4, height, shade)
    for cy in range(top + 18, top + height - 10, 34):
        img.fill_rect(x - 1, cy, width + 2, 5, shade)
        img.hline(x - 1, cy, width + 2, light)
        for gx in range(x + 5, x + width - 5, 8):
            img.set(gx, cy + 2, accent)
    # capital
    img.fill_rect(x - 6, top - 8, width + 12, 9, shade)
    img.hline(x - 6, top - 8, width + 12, light)
    img.fill_rect(x - 4, top - 12, width + 8, 5, base)
    img.hline(x - 4, top - 12, width + 8, light)
    # base
    img.fill_rect(x - 5, top + height - 6, width + 10, 8, shade)
    img.hline(x - 5, top + height - 6, width + 10, light)


def sun_background(theme):
    rng = random.Random("sun-temple-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(78, 48, 86)), (0.2, rgba(142, 78, 104)), (0.42, rgba(216, 122, 94)),
                    (0.6, rgba(250, 182, 104)), (0.76, rgba(255, 224, 150)), (1.0, rgba(104, 64, 66))])
    # big rising sun with halo and soft rays
    sx, sy = 320, 196
    for r, a in ((138, 8), (112, 12), (88, 16), (66, 22), (48, 30)):
        img.ellipse(sx, sy, r, r, with_alpha(rgba(255, 226, 150), a), blend=True)
    for i in range(16):
        ang = -math.pi + i * math.pi / 15.0
        x1, y1 = sx + math.cos(ang) * 300, sy + math.sin(ang) * 230
        for k in range(120):
            t = k / 119.0
            px, py = sx + (x1 - sx) * t * 0.9, sy + (y1 - sy) * t * 0.7
            if k % 2 == 0:
                img.blend(int(px), int(py), with_alpha(rgba(255, 236, 170), 16))
    img.ellipse(sx, sy, 40, 40, rgba(255, 232, 160))
    img.ellipse(sx - 4, sy - 4, 33, 33, rgba(255, 246, 206))
    img.ellipse(sx - 8, sy - 8, 22, 22, (255, 252, 232, 255))
    # glowing cloud streaks
    for cx, cy, rx, ry, a in ((90, 120, 88, 11, 46), (250, 86, 74, 9, 40), (420, 112, 96, 12, 44),
                              (560, 152, 70, 10, 40), (160, 170, 64, 8, 34), (470, 190, 86, 9, 34)):
        img.ellipse(cx, cy, rx, ry, with_alpha(rgba(255, 232, 196), a), blend=True)
        img.ellipse(cx - rx * 0.2, cy - ry * 0.3, rx * 0.6, ry * 0.5, with_alpha(rgba(255, 246, 224), a + 16), blend=True)
    # far mountain ridges
    for pts, col in (((0, 238, 130, 196, 210, 222), rgba(118, 72, 92)), ((210, 222, 320, 172, 430, 200, 540, 162, 640, 208), rgba(100, 60, 86))):
        prev = None
        for px in range(0, BG_W, 4):
            # piecewise linear silhouette from the control points
            y = 240
            for i in range(0, len(pts) - 2, 2):
                x0, y0 = pts[i], pts[i + 1]
                x1, y1 = pts[i + 2], pts[i + 3]
                if x0 <= px <= x1:
                    t = (px - x0) / float(max(x1 - x0, 1))
                    y = int(y0 + (y1 - y0) * t)
                    break
            if prev is not None:
                img.fill_rect(px, y, 4, 260 - y, col)
            prev = y
    # far stepped temple silhouettes
    far = rgba(92, 54, 74)
    for cx, base_w, tiers in ((110, 70, 3), (540, 86, 4)):
        for tier in range(tiers):
            tw = int(base_w * (1.0 - tier * 0.2))
            ty = 226 - tier * 16
            img.fill_rect(cx - tw // 2, ty, tw, 18, far)
            img.hline(cx - tw // 2, ty, tw, mix(far, rgba(255, 190, 120), 0.35))
        img.fill_rect(cx - 8, 226 - tiers * 16 - 10, 16, 12, far)
    # courtyard floor band
    img.fill_rect(0, 286, BG_W, 74, rgba(118, 76, 62))
    img.hline(0, 286, BG_W, rgba(250, 206, 128))
    for x in range(0, BG_W, 64):
        img.vline(x, 292, 68, rgba(84, 52, 48))
    # pillars with banners
    base, light, shade, accent = rgba(224, 174, 100), rgba(255, 226, 152), rgba(146, 98, 68), theme["accent"]
    for px in (34, 130, 490, 574):
        _pillar(img, px, 108, 26, 180, base, light, shade, accent)
    # central archway with sun emblem
    ax = 250
    img.fill_rect(ax, 150, 140, 138, rgba(122, 80, 66))
    img.ellipse(ax + 70, 152, 70, 62, rgba(122, 80, 66))
    img.fill_rect(ax + 12, 168, 116, 120, rgba(54, 34, 48))
    img.ellipse(ax + 70, 168, 58, 50, rgba(54, 34, 48))
    # warm sunrise light glowing inside the doorway (the arch crown stays shaded)
    for y in range(170, 288):
        for x in range(ax + 12, ax + 128):
            t = (y - 170) / 118.0
            base_col = mix(rgba(58, 34, 56), rgba(236, 148, 82), t ** 1.25)
            glow = max(0.0, 1.0 - math.hypot(x - (ax + 70), (y - 286) * 0.92) / 80.0)
            col = mix(base_col, rgba(255, 244, 200), min(1.0, glow * 1.4) ** 1.5 * 0.92)
            img.set(x, y, col)
    for y in range(126, 170):
        k = (y - 168) / 50.0
        half = int(58 * math.sqrt(max(0.0, 1.0 - k * k)))
        if half <= 0:
            continue
        for x in range(ax + 70 - half, ax + 70 + half):
            t = clamp01((y - 122) / 48.0)
            img.set(x, y, mix(rgba(46, 28, 48), rgba(120, 68, 76), t))
    img.fill_rect(ax - 8, 146, 156, 10, shade)
    img.hline(ax - 8, 146, 156, light)
    for i in range(70):
        ang = math.pi + i * math.pi / 69
        img.set(int(ax + 70 + math.cos(ang) * 74), int(152 + math.sin(ang) * 66), mix(accent, light, 0.4))
    # a carved sun above the arch and short rays fanning over the doorway
    for i in range(9):
        ang = -math.pi + i * math.pi / 8.0
        ex = ax + 70 + math.cos(ang) * 36
        ey = 168 + math.sin(ang) * 30
        img.fill_rect(int(ex) - 3, int(ey) - 1, 6, 4, rgba(255, 226, 150))
    _sun_disc(img, ax + 70, 110, 15, accent, (255, 250, 214, 255), mix(shade, accent, 0.35), 12, 6.0)
    # hanging sun banners between the pillars
    for bx, bw, col in ((78, 30, rgba(186, 66, 72)), (152, 24, rgba(214, 152, 62)), (518, 30, rgba(186, 66, 72)), (562, 24, rgba(214, 152, 62))):
        img.fill_rect(bx, 92, bw, 62, col)
        img.fill_rect(bx, 92, bw, 4, lighten(col, 40))
        img.fill_rect(bx + bw // 2 - 1, 88, 3, 6, rgba(70, 44, 40))
        for i in range(bw):
            cut = abs(i - bw // 2) // 2
            img.vline(bx + i, 154 - cut, cut + 1, rgba(0, 0, 0, 0))
        _sun_disc(img, bx + bw // 2, 122, 6.5, (255, 226, 140, 255), (255, 248, 214, 255), darken(col, 30), 8, 2.6)
    # sunflowers and vines climbing the pillars
    for px in (40, 136, 496, 580):
        for i in range(30):
            vx = px + (i * 7) % 22
            vy = 270 - i * 3
            img.fill_rect(vx, vy, 2, 4, rgba(84, 132, 78))
            if i % 3 == 0:
                img.set(vx + (2 if i % 2 else -2), vy + 1, rgba(128, 178, 98))
                img.set(vx + (3 if i % 2 else -1), vy, rgba(168, 208, 108))
        for fx, fy in ((px + 6, 280), (px + 20, 256), (px + 10, 228)):
            for i in range(8):
                ang = i * math.tau / 8.0
                img.circle(fx + math.cos(ang) * 5, fy + math.sin(ang) * 5, 2.6, rgba(250, 190, 62))
            img.circle(fx, fy, 3.4, rgba(122, 74, 42))
            img.circle(fx - 0.6, fy - 0.6, 2.0, rgba(164, 100, 54))
    # palm fronds framing the corners
    _palm(img, 6, 360, 156, -30, rgba(64, 96, 72, 255), rgba(120, 152, 92, 255), rng)
    _palm(img, 634, 360, 164, 28, rgba(64, 96, 72, 255), rgba(120, 152, 92, 255), rng)
    # stone braziers with flames on the courtyard corners
    for bx in (26, 606):
        img.fill_rect(bx - 4, 300, 10, 26, rgba(96, 64, 54))
        img.fill_rect(bx - 9, 294, 20, 8, rgba(134, 90, 64))
        img.hline(bx - 9, 294, 20, rgba(226, 168, 100))
        img.ellipse(bx + 1, 284, 14, 12, with_alpha(rgba(255, 190, 90), 46), blend=True)
        for i in range(9):
            fx = bx + 1 + rng.randrange(-5, 6)
            h = rng.randrange(8, 18)
            img.fill_rect(fx, 292 - h, 2, h, rgba(255, 200, 96))
            img.set(fx, 292 - h, rgba(255, 246, 196))
    # golden dust motes and sparkles drifting through the courtyard
    for _ in range(54):
        dx, dy = rng.randrange(16, BG_W - 16), rng.randrange(60, 300)
        col = rgba(255, 236, 168) if rng.random() < 0.6 else rgba(255, 208, 128)
        img.blend(dx, dy, with_alpha(col, rng.randrange(70, 200)))
    for _ in range(8):
        _sparkle(img, rng.randrange(30, BG_W - 30), rng.randrange(90, 270), rgba(255, 244, 196), 2)
    return img
