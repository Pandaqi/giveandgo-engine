"""Polished art for the four later arena themes (Crystal Caverns, Ember Keep,
Frozen Spire, Sky Citadel), built to the Mossy Ruins standard.

Each theme gets its own weathered solid tile painter (`themed_solid_tile`) and
its own hand-composed 640x360 backdrop (`crystal_background`,
`ember_background`, `frozen_background`, `sky_background`). Pure standard
library; uses only the raster toolkit.
"""
import math
import random

from raster import Image, rgba, with_alpha, mix, darken, lighten

TILE = 32
BG_W, BG_H = 640, 360


def _gradient(img, stops):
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


def _stars(img, rng, count, max_y, color, big_chance=0.14):
    for _ in range(count):
        x, y = rng.randrange(BG_W), rng.randrange(0, max_y)
        a = rng.randrange(40, 170)
        img.blend(x, y, with_alpha(color, a))
        if rng.random() < big_chance:
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                img.blend(x + ox, y + oy, with_alpha(color, a // 3))


def _sparkle(img, x, y, color, size=2):
    img.blend(x, y, with_alpha(color, 235))
    for i in range(1, size + 1):
        img.blend(x - i, y, with_alpha(color, 150 // i))
        img.blend(x + i, y, with_alpha(color, 150 // i))
        img.blend(x, y - i, with_alpha(color, 150 // i))
        img.blend(x, y + i, with_alpha(color, 150 // i))


def _brick_body(theme, seed):
    """Weathered two-brick face shared by all later themes."""
    rng = random.Random(seed)
    img = Image(TILE, TILE)
    base, shade_c, mortar, light = theme["base"], theme["shade"], theme["mortar"], theme["light"]
    for row in range(2):
        y0 = row * 16
        row_col = base if row == 0 else mix(base, shade_c, 0.24)
        img.fill_rect(0, y0, TILE, 16, row_col)
        img.hline(0, y0, TILE, mix(row_col, light, 0.5))
        img.hline(0, y0 + 1, TILE, mix(row_col, light, 0.2))
        img.hline(0, y0 + 15, TILE, mortar)
        joint = 16 if row == 0 else 0
        img.vline(joint, y0, 15, mortar)
        img.vline((joint + 1) % TILE, y0 + 1, 13, mix(row_col, light, 0.28))
    for _ in range(8):
        px, py = rng.randrange(2, 29), rng.randrange(3, 28)
        img.fill_rect(px, py, rng.randrange(1, 3), rng.randrange(1, 3), mix(img.get(px, py), shade_c, 0.22))
    for _ in range(24):
        x, y = rng.randrange(TILE), rng.randrange(TILE)
        c = mix(img.get(x, y), shade_c if rng.random() < 0.6 else light, 0.35)
        img.set(x, y, c)
    return img, rng


def _edges(img, theme, mask):
    top_open, right_open, bottom_open, left_open = not (mask & 1), not (mask & 2), not (mask & 4), not (mask & 8)
    if bottom_open:
        img.hline(0, 28, TILE, mix(theme["base"], theme["bottom"], 0.6))
        img.fill_rect(0, 29, TILE, 2, theme["bottom"])
        img.hline(0, 31, TILE, theme["outline"])
    if left_open:
        img.vline(0, 0, TILE, theme["outline"])
        img.vline(1, 1, TILE - 2, mix(theme["side"], theme["light"], 0.35))
        img.vline(2, 2, TILE - 4, theme["side"])
    if right_open:
        img.vline(TILE - 1, 0, TILE, theme["outline"])
        img.vline(TILE - 2, 1, TILE - 2, mix(theme["base"], theme["shade"], 0.7))
        img.vline(TILE - 3, 2, TILE - 4, mix(theme["base"], theme["shade"], 0.4))
    if top_open:
        img.hline(0, 0, TILE, theme["outline"])
    corners = ((top_open and left_open, 0, 0, 1, 1), (top_open and right_open, TILE - 1, 0, -1, 1),
               (bottom_open and left_open, 0, TILE - 1, 1, -1), (bottom_open and right_open, TILE - 1, TILE - 1, -1, -1))
    for on, cx, cy, dx, dy in corners:
        if on:
            img.set(cx, cy, (0, 0, 0, 0))
            img.set(cx + dx, cy, theme["outline"])
            img.set(cx, cy + dy, theme["outline"])
    return top_open, right_open, bottom_open, left_open


def themed_solid_tile(theme, mask, seed, style):
    img, rng = _brick_body(theme, seed)
    top_open, right_open, bottom_open, left_open = not (mask & 1), not (mask & 2), not (mask & 4), not (mask & 8)
    cap, cap_hi, cap_bump, outline = theme["cap"], theme["cap_hi"], theme["cap_bump"], theme["outline"]
    if top_open:
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.fill_rect(0, 2, TILE, 3, cap)
        img.hline(0, 4, TILE, cap_bump)
        for x in range(3, 29):
            roll = rng.random()
            if style == "crystal":
                if roll < 0.16:
                    px = x + rng.randrange(0, 3)
                    img.set(px, 3, cap_hi)
                    img.set(px + 1, 2, cap_hi)
                    img.set(px, 2, lighten(cap, 60))
                    img.set(px + 1, 3, cap)
                elif roll > 0.86:
                    img.set(x, 1, cap_hi)
                    img.set(x, 5, cap_bump)
            elif style == "ember":
                if roll < 0.2:
                    img.fill_rect(x, 2, 2 + rng.randrange(0, 2), 2, cap_hi)
                elif roll > 0.9:
                    img.set(x, 5, cap_bump)
                    img.set(x, 1, lighten(cap_hi, 40))
            elif style == "frost":
                if roll < 0.3:
                    px = x + rng.randrange(0, 3)
                    img.set(px, 5, cap)
                    img.set(px, 6, cap_hi if rng.random() < 0.4 else cap)
                    img.set(px + 1, 5, cap_bump)
                if roll > 0.82:
                    img.fill_rect(x, 2, 2, 2, (255, 255, 255, 255))
            else:
                if roll < 0.18:
                    img.fill_rect(x, 2, 2, 2, cap_hi)
                    img.set(x, 1, (255, 250, 220, 255))
                elif roll > 0.9:
                    img.set(x, 5, cap_bump)
    if style == "crystal":
        for _ in range(2):
            gx, gy = rng.randrange(5, 25), rng.randrange(8, 25)
            img.fill_rect(gx, gy, 2, 2, cap_hi)
            img.set(gx + 2, gy + 2, with_alpha(rgb(theme["accent"]), 150))
            img.set(gx - 1, gy - 1, theme["shade"])
    elif style == "ember":
        for _ in range(2):
            cx, cy = rng.randrange(5, 24), rng.randrange(7, 24)
            img.set(cx, cy, rgba(255, 150, 60))
            img.set(cx + 1, cy + 1, rgba(214, 90, 40))
            if rng.random() < 0.6:
                img.set(cx + 2, cy + 1, rgba(150, 60, 34))
        for sx in (4, 27):
            img.set(sx, 8, lighten(theme["light"], 40))
            img.set(sx, 24, lighten(theme["light"], 40))
    elif style == "frost":
        for _ in range(3):
            fx, fy = rng.randrange(4, 27), rng.randrange(8, 26)
            img.set(fx, fy, rgba(226, 244, 255))
            img.set(fx + 1, fy, rgba(170, 210, 240))
        if bottom_open:
            for ix in range(4, TILE - 2, 6):
                if rng.random() < 0.6:
                    length = 2 + rng.randrange(0, 4)
                    img.fill_rect(ix, 27, 2, length, rgba(220, 242, 255))
                    img.set(ix + 1, 27 + length - 1, rgba(160, 204, 236))
        if left_open or right_open:
            ex = 1 if left_open else TILE - 2
            for iy in range(6, 20, 5):
                img.set(ex, iy, rgba(232, 248, 255))
    else:
        for gx in (8, 12, 20, 24):
            img.set(gx, rng.randrange(9, 13), cap_hi)
        img.hline(6, 20, 20, with_alpha(cap, 70))
        img.set(16, 12, lighten(theme["light"], 70))
    _edges_finish = _edges(img, theme, mask)
    return img


def rgb(c):
    return (c[0], c[1], c[2])


# --- Crystal Caverns ---------------------------------------------------------

def _crystal(img, cx, base_y, h, w, col, alpha=255):
    glow = with_alpha(lighten(col, 50), 30)
    img.ellipse(cx, base_y - h * 0.45, int(w * 1.9), int(h * 0.75), glow, blend=True)
    for i in range(h):
        t = i / float(max(h - 1, 1))
        half = int(round(min(t * 2.2, 1.0 - t * 0.55) * w))
        half = max(half, 0)
        y = base_y - i
        c = mix(lighten(col, 40), col, t)
        if half == 0:
            img.blend(cx, y, with_alpha(lighten(col, 90), alpha))
        else:
            for x in range(cx - half, cx + half + 1):
                k = (x - (cx - half)) / float(max(half * 2, 1))
                shade_c = mix(c, lighten(col, 90), 0.5) if k < 0.32 else (darken(c, 45) if k > 0.66 else c)
                img.blend(x, y, with_alpha(shade_c, alpha))
    img.blend(cx - max(w // 3, 1), base_y - int(h * 0.72), with_alpha((240, 252, 255), 190))


def crystal_background(theme):
    rng = random.Random("crystal-caverns-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(8, 6, 30)), (0.3, rgba(22, 16, 62)), (0.58, rgba(40, 28, 96)),
                    (0.8, rgba(34, 26, 88)), (1.0, rgba(14, 12, 48))])
    _stars(img, rng, 130, 250, rgba(190, 226, 255), 0.18)
    # glowing distant cave mouth
    for rx, ry, a in ((160, 98, 6), (126, 78, 8), (96, 60, 12), (68, 42, 18)):
        img.ellipse(360, 232, rx, ry, with_alpha(rgba(110, 190, 245), a), blend=True)
    img.ellipse(360, 238, 42, 28, with_alpha(rgba(170, 226, 255), 26), blend=True)
    # ceiling stalactites
    ceil = rgba(12, 10, 44)
    x = 0
    while x < BG_W:
        w = rng.randrange(8, 24)
        h = rng.randrange(14, 58)
        img.fill_rect(x, 0, w, 8, ceil)
        for i in range(h):
            t = i / float(h)
            half = max(int((1.0 - t) * w * 0.5), 0)
            img.fill_rect(x + w // 2 - half, 8 + i, half * 2 + 1, 1, ceil)
        if rng.random() < 0.4:
            _crystal(img, x + w // 2, 10 + int(h * 0.35), rng.randrange(10, 20), rng.randrange(3, 6),
                     rgba(110, 220, 250), 150)
        x += w + rng.randrange(6, 26)
    # far rock pillars
    far = rgba(24, 18, 66)
    for bx, bw, bh in ((46, 34, 210), (122, 22, 150), (524, 28, 190), (586, 42, 250)):
        cx = bx + bw // 2
        for i in range(22):
            half = int((i / 22.0) * bw * 0.5) + 2
            img.fill_rect(cx - half, BG_H - bh + (22 - i) * 1, half * 2 + 1, 2, far)
        img.fill_rect(cx - bw // 2, BG_H - bh + 22, bw, bh - 22, far)
        img.vline(cx - bw // 4, BG_H - bh + 30, bh - 40, mix(far, rgba(90, 70, 160), 0.3))
        img.vline(cx - bw // 4 + 1, BG_H - bh + 34, bh - 50, mix(far, rgba(90, 70, 160), 0.2))
    # mid ledges with big crystal clusters
    mid = rgba(16, 12, 48)
    for lx, ly, lw in ((0, 300, 150), (470, 316, 170), (220, 286, 70)):
        img.fill_rect(lx, ly, lw, BG_H - ly, mid)
        img.fill_rect(lx, ly - 3, lw, 3, mix(mid, rgba(120, 190, 230), 0.25))
    clusters = ((38, 300, 58, 11, rgba(120, 228, 255)), (78, 300, 38, 8, rgba(160, 130, 245)),
                (118, 300, 26, 6, rgba(120, 228, 255)), (506, 316, 46, 9, rgba(160, 130, 245)),
                (552, 316, 66, 12, rgba(120, 228, 255)), (606, 316, 34, 7, rgba(150, 200, 250)),
                (252, 286, 24, 6, rgba(140, 236, 255)), (360, 252, 20, 5, rgba(170, 226, 255)))
    for cx, by, h, w, col in clusters:
        _crystal(img, cx, by, h, w, col)
        _crystal(img, cx + w + 4, by, int(h * 0.62), max(int(w * 0.7), 3), darken(col, 25))
    # crystals growing from the cave floor silhouettes
    near = rgba(8, 8, 34)
    for gx in range(0, BG_W, 32):
        h = 18 + rng.randrange(0, 14) + (rng.randrange(8, 24) if rng.random() < 0.25 else 0)
        img.fill_rect(gx, BG_H - h, 32, h, near)
    for cx, by, h, w, col in ((160, BG_H - 14, 26, 6, rgba(96, 190, 240)), (596, BG_H - 16, 30, 6, rgba(140, 110, 230)),
                              (330, BG_H - 12, 20, 5, rgba(96, 190, 240))):
        _crystal(img, cx, by, h, w, col, 220)
    # drifting mist and motes
    for my, a in ((262, 18), (274, 24), (288, 18)):
        img.fill_rect(0, my, BG_W, 3, with_alpha(rgba(140, 206, 246), a), blend=True)
    for _ in range(36):
        mx, my = rng.randrange(20, BG_W - 20), rng.randrange(150, BG_H - 60)
        img.blend(mx, my, with_alpha(rgba(190, 240, 255), rng.randrange(90, 200)))
        if rng.random() < 0.3:
            _sparkle(img, mx + 1, my + 1, rgba(200, 244, 255), 1)
    # foreground hanging crystals
    for cx in (204, 300, 452):
        length = rng.randrange(16, 34)
        img.vline(cx, 0, length, rgba(70, 150, 200))
        _crystal(img, cx, length + 12, 12, 4, rgba(130, 226, 255), 210)
    return img


# --- Ember Keep --------------------------------------------------------------

def _battlement(img, x, y, w, color, step=8):
    img.fill_rect(x, y, w, 5, color)
    for bx in range(x, x + w - 3, step):
        img.fill_rect(bx, y - 4, 4, 4, color)


def _window(img, x, y, w=3, h=5):
    img.fill_rect(x, y, w, h, rgba(255, 176, 72))
    img.fill_rect(x, y, w, 1, rgba(255, 232, 150))
    img.ellipse(x + 1, y + 2, 5, 5, with_alpha(rgba(255, 140, 50), 40), blend=True)


def ember_background(theme):
    rng = random.Random("ember-keep-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(16, 6, 18)), (0.26, rgba(44, 14, 26)), (0.5, rgba(104, 32, 30)),
                    (0.72, rgba(178, 66, 34)), (0.86, rgba(236, 120, 48)), (1.0, rgba(120, 40, 28))])
    _stars(img, rng, 70, 150, rgba(255, 210, 180), 0.1)
    # low sun behind the keep
    for r, a in ((96, 14), (78, 18), (62, 24), (48, 30)):
        img.ellipse(430, 214, r, r, with_alpha(rgba(255, 170, 90), a), blend=True)
    img.ellipse(430, 214, 40, 40, rgba(255, 214, 132), blend=True)
    img.ellipse(430, 210, 34, 34, rgba(255, 238, 180), blend=True)
    # smoke bands
    for cx, cy, rx, ry, a in ((90, 70, 120, 14, 40), (300, 44, 150, 12, 36), (540, 86, 110, 12, 40),
                              (200, 110, 90, 8, 28), (470, 120, 100, 8, 26)):
        img.ellipse(cx, cy, rx, ry, with_alpha(rgba(30, 12, 22), a), blend=True)
    # distant volcano range
    far = rgba(58, 22, 30)
    for px, pw, ph in ((0, 150, 70), (170, 170, 96), (330, 130, 62), (470, 170, 86)):
        for i in range(ph):
            half = int((i / float(ph)) * pw * 0.5)
            img.fill_rect(px + pw // 2 - half, 250 - ph + i + 60, half * 2 + 1, 1, far)
    img.fill_rect(0, 300, BG_W, BG_H - 300, rgba(44, 16, 24))
    # lava river glow near the horizon
    for y in range(292, 318):
        a = 90 - int(abs(y - 304) * 6)
        if a > 0:
            img.fill_rect(0, y, BG_W, 1, with_alpha(rgba(255, 130, 50), a), blend=True)
    img.fill_rect(0, 304, BG_W, 4, rgba(255, 150, 60, 160))
    # main keep silhouette
    dark = rgba(26, 12, 20)
    mid = rgba(42, 18, 26)
    towers = ((60, 150, 54, 210), (124, 196, 40, 164), (176, 120, 46, 240), (300, 236, 56, 124),
              (366, 170, 40, 190), (418, 214, 48, 146), (494, 140, 58, 220), (556, 180, 44, 180))
    for tx, ty, tw, th in towers:
        img.fill_rect(tx, ty, tw, th, dark)
        _battlement(img, tx - 3, ty, tw + 6, dark)
        img.fill_rect(tx + 3, ty + 8, 3, th - 8, mid)
    # pointed roofs on the tallest towers
    for tx, ty, tw in ((300, 236, 56), (366, 170, 40), (556, 180, 44)):
        for i in range(26):
            half = int((i / 26.0) * tw * 0.56)
            img.fill_rect(tx + tw // 2 - half, ty - 26 + i, half * 2 + 1, 1, dark)
        img.vline(tx + tw // 2, ty - 36, 10, dark)
    # lit windows and torch sparks
    for wx, wy in ((76, 176), (76, 210), (138, 216), (138, 248), (196, 170), (196, 208), (196, 244),
                   (322, 170), (322, 204), (322, 238), (386, 208), (386, 240), (438, 236), (438, 268),
                   (520, 176), (520, 214), (520, 250), (574, 214), (574, 248), (220, 280), (478, 282)):
        _window(img, wx, wy)
    # gate with glowing forge light
    img.fill_rect(286, 276, 26, 40, rgba(24, 10, 18))
    img.ellipse(299, 280, 13, 13, rgba(24, 10, 18))
    img.ellipse(299, 290, 9, 14, with_alpha(rgba(255, 140, 56), 200), blend=True)
    img.vline(299, 284, 32, rgba(40, 18, 24))
    # chain bridge between towers
    for bx in range(160, 300, 6):
        sag = int(8 * math.sin((bx - 160) / 140.0 * math.pi))
        img.fill_rect(bx, 262 + sag, 4, 2, rgba(20, 8, 14))
    # lava fall on the right
    for i, (lx, lw) in enumerate(((600, 6), (608, 4))):
        img.fill_rect(lx, 196, lw, 108, rgba(255, 150, 62, 210))
        img.fill_rect(lx, 196, 1, 108, rgba(255, 232, 150))
        img.ellipse(lx + 2, 306, 12, 5, with_alpha(rgba(255, 130, 50), 110), blend=True)
    # mid ground silhouette
    for x in range(0, BG_W, 18):
        h = 22 + rng.randrange(0, 16)
        img.fill_rect(x, BG_H - h, 18, h, rgba(20, 8, 14))
        if rng.random() < 0.22:
            img.fill_rect(x + 4, BG_H - h - 8, 3, 8, rgba(20, 8, 14))
    # embers rising
    for _ in range(90):
        ex, ey = rng.randrange(BG_W), rng.randrange(40, BG_H - 30)
        col = rgba(255, 200, 110) if rng.random() < 0.4 else rgba(255, 130, 56)
        img.blend(ex, ey, with_alpha(col, rng.randrange(110, 240)))
        if rng.random() < 0.25:
            img.ellipse(ex, ey, 2, 2, with_alpha(col, 50), blend=True)
    return img


# --- Frozen Spire ------------------------------------------------------------

def _mountain(img, cx, base_y, half_w, height, col, snow):
    snow_h = int(height * 0.36)
    for i in range(height):
        t = i / float(height)
        half = max(int(t * half_w), 0)
        y = base_y - height + i
        img.fill_rect(cx - half, y, half * 2 + 1, 1, col)
        if i < snow_h:
            k = 1.0 - i / float(max(snow_h - 1, 1))
            sw = max(int(half * 0.9), 1) if i < snow_h - 4 else int(half * k * 0.9)
            if sw > 0:
                img.fill_rect(cx - half, y, min(sw, half * 2 + 1), 1, snow)
                img.fill_rect(cx + half - sw + 1, y, sw, 1, snow)
        img.fill_rect(cx + max(half - 2, 0), y, min(2, half + 1), 1, darken(col, 18))


def frozen_background(theme):
    rng = random.Random("frozen-spire-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(6, 14, 42)), (0.28, rgba(16, 38, 84)), (0.52, rgba(46, 86, 136)),
                    (0.72, rgba(108, 158, 196)), (0.86, rgba(178, 214, 232)), (1.0, rgba(120, 164, 200))])
    _stars(img, rng, 150, 220, rgba(226, 240, 255), 0.2)
    # aurora ribbons
    for band, (y0, tint, amp) in enumerate(((58, rgba(110, 244, 196), 22), (92, rgba(130, 190, 255), 18), (34, rgba(180, 140, 255), 16))):
        for x in range(BG_W):
            y = int(y0 + amp * math.sin(x * 0.011 + band * 1.7) + 7 * math.sin(x * 0.027 + band))
            for k in range(12):
                img.blend(x, y + k, with_alpha(tint, max(6, 40 - k * 3)))
    # moon
    mx, my = 486, 72
    for r, a in ((64, 12), (52, 18), (44, 26)):
        img.circle(mx, my, r, with_alpha(rgba(200, 226, 255), a), blend=True)
    img.circle(mx, my, 32, rgba(230, 240, 252), blend=True)
    img.circle(mx - 5, my - 5, 26, rgba(246, 251, 255), blend=True)
    for cx, cy, cr in ((-10, -6, 5), (9, 8, 6), (-2, 13, 4), (14, -10, 3)):
        img.circle(mx + cx, my + cy, cr, rgba(190, 208, 232, 120), blend=True)
    # far snow ranges
    _mountain(img, 70, 268, 120, 96, rgba(56, 94, 142), rgba(176, 208, 232))
    _mountain(img, 190, 268, 88, 68, rgba(48, 82, 130), rgba(160, 196, 224))
    _mountain(img, 330, 268, 130, 104, rgba(52, 88, 138), rgba(170, 204, 230))
    _mountain(img, 470, 268, 96, 74, rgba(46, 78, 126), rgba(158, 194, 222))
    _mountain(img, 590, 268, 110, 92, rgba(54, 90, 140), rgba(172, 206, 232))
    # icy spires
    for cx, top, hw in ((96, 138, 12), (112, 176, 9), (520, 112, 11), (544, 160, 14), (566, 196, 8), (252, 200, 7)):
        img.fill_rect(cx - hw, top, hw * 2, 276 - top, rgba(120, 160, 202))
        img.fill_rect(cx - hw, top, max(hw // 2, 2), 276 - top, rgba(206, 232, 250))
        for i in range(16):
            half = int((i / 16.0) * hw)
            img.fill_rect(cx - half, top - 16 + i, half * 2 + 1, 1, rgba(206, 232, 250))
        img.fill_rect(cx + hw // 2, top + 10, 2, 276 - top - 10, with_alpha(rgba(64, 100, 148), 170))
    # frozen lake band
    for y in range(268, 310):
        t = (y - 268) / 42.0
        img.hline(0, y, BG_W, mix(rgba(150, 196, 226), rgba(70, 112, 162), t))
    for _ in range(46):
        gx, gy = rng.randrange(BG_W), rng.randrange(272, 306)
        img.blend(gx, gy, with_alpha(rgba(232, 246, 255), rng.randrange(70, 170)))
    # snowy pines on the shores
    for px, py, ph in ((26, 300, 44), (60, 300, 32), (590, 300, 48), (614, 300, 34), (470, 298, 26)):
        for tier in range(4):
            half = int((ph * 0.34) * (1.0 - tier * 0.18))
            top = py - ph + tier * int(ph * 0.24)
            for i in range(int(ph * 0.3)):
                hw = int(i / float(ph * 0.3) * half)
                img.fill_rect(px - hw, top + i, hw * 2 + 1, 1, rgba(16, 48, 66))
            img.fill_rect(px - max(half // 2, 1), top, max(half, 2), 2, rgba(214, 236, 250))
        img.fill_rect(px - 2, py - 4, 4, 14, rgba(40, 34, 48))
    # near snow drifts and falling snow
    for x in range(0, BG_W, 24):
        h = 12 + rng.randrange(0, 10)
        img.fill_rect(x, BG_H - h, 24, h, rgba(186, 214, 236))
        img.fill_rect(x, BG_H - h, 24, 2, rgba(238, 248, 255))
    for _ in range(110):
        sx, sy = rng.randrange(BG_W), rng.randrange(BG_H - 20)
        r = rng.choice((0, 0, 0, 1))
        img.blend(sx, sy, with_alpha(rgba(255, 255, 255), rng.randrange(120, 235)))
        if r:
            img.blend(sx + 1, sy, with_alpha(rgba(255, 255, 255), 150))
            img.blend(sx, sy + 1, with_alpha(rgba(255, 255, 255), 150))
    for _ in range(8):
        _sparkle(img, rng.randrange(30, BG_W - 30), rng.randrange(180, 260), rgba(240, 250, 255), 2)
    return img
