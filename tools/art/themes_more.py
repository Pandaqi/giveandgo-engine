"""Art for the five campaign sequel worlds: Sunken Galleon, Clockwork
Foundry, Thornwood Canopy, Neon Rooftops and Desert Caravan.

Each world has its own solid-tile material painter (wood planks, riveted
brass, vertical bark with autumn leaves, slate with a neon strip, sandstone
with turquoise inlay) and its own hand-composed 640x360 backdrop. Pure
standard library; uses only the raster toolkit.
"""
import math
import random

from raster import Image, rgba, with_alpha, mix, darken, lighten
from themes_extra import BG_H, BG_W, TILE, _gradient, _sparkle, _stars


# --- New-theme solid tiles ---------------------------------------------------
def _finish_edges(img, theme, mask):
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


def _galleon_tile(theme, mask, seed):
    rng, img = random.Random(seed), Image(TILE, TILE)
    base, light, mortar = theme["base"], theme["light"], theme["mortar"]
    for row in range(4):
        y0, col = row * 8, mix(base, theme["shade"], 0.12 * row)
        img.fill_rect(0, y0, TILE, 8, col)
        img.hline(0, y0, TILE, mix(col, light, 0.45 if row == 0 else 0.22))
        img.hline(0, y0 + 7, TILE, mortar)
        seam = (8 * row + rng.randrange(0, 20)) % TILE
        img.vline(seam, y0 + 1, 6, mortar)
        img.vline((seam + 1) % TILE, y0 + 1, 5, mix(col, light, 0.22))
        img.set(2, y0 + 3, light if row % 2 else theme["shade"])
        img.set(29, y0 + 3, theme["shade"] if row % 2 else light)
    for _ in range(10):
        gx, gy = rng.randrange(2, 26), rng.randrange(2, 29)
        img.hline(gx, gy, rng.randrange(2, 5), mix(img.get(gx, gy), theme["shade"], 0.4))
    for _ in range(5):
        img.fill_rect(rng.randrange(3, 28), rng.randrange(4, 26), 2, 2, mix(base, rgba(70, 150, 140), 0.35))
    if not (mask & 1):
        cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
        img.fill_rect(0, 1, TILE, 4, cap)
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.hline(0, 4, TILE, cap_bump)
        for x in range(2, 30, 2):
            roll = rng.random()
            if roll < 0.22:
                img.fill_rect(x, 5, 2, 2 + rng.randrange(0, 3), cap_bump)
            elif roll < 0.4:
                img.fill_rect(x, 2, 2, 2, rgba(236, 232, 208))
        for x in range(3, 30, 6):
            img.hline(x, 0, 2, cap_hi)
    for side_open, ex in ((not (mask & 8), 2), (not (mask & 2), TILE - 3)):
        if side_open:
            img.vline(ex, 8, 15, with_alpha(theme["cap"], 150))
    return img


def _clockwork_tile(theme, mask, seed):
    rng, img = random.Random(seed), Image(TILE, TILE)
    base, shade_c, light, mortar = theme["base"], theme["shade"], theme["light"], theme["mortar"]
    for row in range(2):
        y0, col = row * 16, (base if row == 0 else mix(base, shade_c, 0.22))
        img.fill_rect(0, y0, TILE, 16, col)
        img.hline(0, y0, TILE, mix(col, light, 0.55))
        img.fill_rect(0, y0 + 14, TILE, 2, mortar)
        img.vline(0 if row == 0 else 16, y0, 14, mortar)
    for x in range(4, 28, 7):
        img.vline(x, 4, 8, mix(base, light, 0.24))
        img.vline(x + 1, 19, 7, mix(base, light, 0.18))
    for ry in (4, 20):
        for rx in (4, 15, 19, 28):
            img.set(rx, ry, light)
            img.set(rx + 1, ry, shade_c)
    if not (mask & 1):
        cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
        img.fill_rect(0, 1, TILE, 4, cap)
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.hline(0, 4, TILE, cap_bump)
        for x in range(2, 30, 6):
            img.fill_rect(x, 1, 3, 2, cap_hi if (x // 6) % 2 == 0 else lighten(cap, 30))
            img.set(x + 1, 5, cap_bump)
        if rng.random() < 0.5:
            gx = rng.randrange(6, 23)
            img.fill_rect(gx, 6, 4, 3, with_alpha(theme["accent"], 170))
            img.set(gx + 2, 7, rgba(255, 250, 220))
    for side_open, ex in ((not (mask & 8), 2), (not (mask & 2), TILE - 3)):
        if side_open:
            ex2 = ex
            img.vline(ex2, 8, 14, with_alpha(theme["cap_hi"], 190))
    return img


def _canopy_tile(theme, mask, seed):
    rng, img = random.Random(seed), Image(TILE, TILE)
    base, shade_c, light, mortar = theme["base"], theme["shade"], theme["light"], theme["mortar"]
    img.fill_rect(0, 0, TILE, TILE, base)
    for x in range(0, TILE, 4):
        img.vline(x, 0, TILE, mix(base, shade_c if (x // 4) % 2 == 0 else light, 0.28))
        img.vline(x + 1, 0, TILE, mix(base, light, 0.18))
        img.vline(x + 3, 0, TILE, mortar)
    for _ in range(3):
        kx, ky = rng.randrange(3, 28), rng.randrange(6, 26)
        img.ellipse(kx, ky, 2, 3, shade_c)
        img.set(kx, ky, mortar)
    for _ in range(7):
        x, y = rng.randrange(2, 30), rng.randrange(3, 29)
        img.set(x, y, mix(img.get(x, y), light, 0.5))
    if not (mask & 1):
        cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
        img.fill_rect(0, 1, TILE, 5, cap)
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        for x in range(1, 31, 5):
            img.ellipse(x + 2, 3, rng.randrange(2, 5), 2, cap if rng.random() < 0.5 else cap_bump)
            img.ellipse(x + 1, 2, 2, 1, cap_hi)
        for _ in range(3):
            img.set(rng.randrange(4, 28), 5, rgba(190, 44, 60) if rng.random() < 0.4 else rgba(255, 224, 130))
        for x in range(3, 30, 7):
            if rng.random() < 0.6:
                img.fill_rect(x, 6, 1, 2 + rng.randrange(0, 3), cap_bump)
        img.hline(0, 6, TILE, mix(cap_bump, theme["outline"], 0.35))
    if not (mask & 4) and rng.random() < 0.5:
        img.vline(rng.randrange(4, 26), 25, 4, theme["cap_bump"])
    return img




def _neon_tile(theme, mask, seed):
    rng, img = random.Random(seed), Image(TILE, TILE)
    base, shade_c, light, mortar = theme["base"], theme["shade"], theme["light"], theme["mortar"]
    img.fill_rect(0, 0, TILE, TILE, base)
    img.fill_rect(0, 0, TILE, 15, mix(base, light, 0.10))
    img.hline(0, 15, TILE, mortar)
    img.hline(0, 16, TILE, mix(shade_c, base, 0.4))
    img.vline(15, 0, 15, mortar)
    img.vline(16, 16, 16, mix(mortar, base, 0.4))
    for _ in range(7):
        x, y = rng.randrange(2, 30), rng.randrange(2, 29)
        img.set(x, y, mix(img.get(x, y), shade_c, 0.35))
    for _ in range(2):
        wx, wy = rng.randrange(3, 25), rng.randrange(19, 27)
        col_w = rgba(96, 238, 255) if rng.random() < 0.5 else rgba(255, 96, 190)
        img.fill_rect(wx, wy, 3, 2, col_w)
        img.ellipse(wx + 1, wy + 1, 5, 4, with_alpha(col_w, 40), blend=True)
    if not (mask & 1):
        cap, cap_hi = theme["cap"], theme["cap_hi"]
        img.fill_rect(0, 1, TILE, 4, mix(base, rgba(12, 8, 30), 0.55))
        img.hline(0, 2, TILE, cap)
        img.hline(0, 3, TILE, lighten(cap, 60))
        img.hline(0, 4, TILE, darken(cap, 40))
        for x in range(0, TILE, 4):
            if (x // 4 + seed) % 3 == 0:
                img.set(x, 2, cap_hi)
        for x in range(0, TILE, 2):
            img.blend(x, 1, with_alpha(cap, 44))
            img.blend(x, 5, with_alpha(cap, 30))
        if rng.random() < 0.3:
            ax = rng.randrange(5, 26)
            img.vline(ax, 1, 3, mix(light, cap_hi, 0.4))
            img.set(ax, 1, cap_hi)
    for side_open, ex, ox in ((not (mask & 8), 2, 1), (not (mask & 2), TILE - 3, -1)):
        if side_open:
            img.vline(ex, 8, 12, with_alpha(theme["cap_hi"], 200))
            img.vline(ex + ox, 8, 12, with_alpha(theme["cap"], 90))
    return img


def _sandstone_tile(theme, mask, seed):
    rng, img = random.Random(seed), Image(TILE, TILE)
    base, shade_c, light, mortar = theme["base"], theme["shade"], theme["light"], theme["mortar"]
    for row in range(2):
        y0, col = row * 16, (base if row == 0 else mix(base, shade_c, 0.18))
        img.fill_rect(0, y0, TILE, 16, col)
        img.hline(0, y0, TILE, mix(col, light, 0.55))
        img.fill_rect(0, y0 + 15, TILE, 1, mortar)
        joint = 10 if row == 0 else 26
        img.vline(joint, y0, 15, mortar)
        img.vline((joint + 1) % TILE, y0 + 1, 13, mix(col, light, 0.3))
    for _ in range(9):
        x, y = rng.randrange(2, 30), rng.randrange(3, 29)
        img.set(x, y, mix(img.get(x, y), light if rng.random() < 0.5 else shade_c, 0.35))
    if rng.random() < 0.6:
        cx, cy = rng.randrange(5, 24), rng.randrange(4, 24)
        for _ in range(5):
            img.set(cx, cy, mortar)
            cx, cy = cx + rng.choice((-1, 0, 1)), cy + 1
    if not (mask & 1):
        cap, cap_hi, cap_bump = theme["cap"], theme["cap_hi"], theme["cap_bump"]
        img.fill_rect(0, 1, TILE, 6, cap)
        img.hline(0, 1, TILE, cap_hi if mask & 14 else cap)
        img.hline(0, 2, TILE, cap_hi)
        img.hline(0, 4, TILE, cap_bump)
        img.hline(0, 5, TILE, theme["accent"])
        img.hline(0, 6, TILE, darken(theme["accent"], 55))
        for x in range(4, 30, 8):
            img.set(x, 3, rgba(255, 250, 220))
            img.set(x, 4, cap_bump)
    for side_open, ex in ((not (mask & 8), 2), (not (mask & 2), TILE - 3)):
        if side_open:
            for iy in range(8, 26, 2):
                img.set(ex, iy, with_alpha(theme["accent"], 170))
    return img


TILE_STYLES = {"galleon": _galleon_tile, "clockwork": _clockwork_tile, "canopy": _canopy_tile,
               "neon": _neon_tile, "sandstone": _sandstone_tile}


def new_solid_tile(theme, mask, seed, style):
    img = TILE_STYLES[style](theme, mask, seed)
    _finish_edges(img, theme, mask)
    return img


# --- New-theme backdrops ----------------------------------------------------
def _bubble(img, x, y, r):
    img.ring(x, y, max(r - 1.0, 0.5), r, with_alpha(rgba(210, 250, 250), 190))
    if r >= 2:
        img.set(x - r + 2, y - r + 2, with_alpha(rgba(255, 255, 255), 220))


def _blob(img, cx, cy, rx, ry, col, col2=None, alpha=255):
    img.ellipse(cx, cy, rx, ry, with_alpha(col, alpha), blend=True)
    if col2 is not None:
        img.ellipse(cx - rx * 0.25, cy - ry * 0.3, rx * 0.55, ry * 0.5, with_alpha(col2, alpha), blend=True)


def sunken_background(theme):
    rng = random.Random("sunken-galleon-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(6, 40, 62)), (0.25, rgba(10, 66, 86)), (0.5, rgba(16, 92, 102)),
                    (0.75, rgba(10, 62, 82)), (1.0, rgba(4, 28, 46))])
    for x0, w, a in ((70, 46, 22), (210, 70, 18), (400, 54, 20), (540, 40, 16)):
        for i in range(150):
            img.fill_rect(x0 + i * 9 // 20, i, max(w - i // 5, 4), 2,
                          with_alpha(rgba(150, 240, 230), max(a - i // 12, 0)), blend=True)
    for cx, h, w in ((80, 84, 220), (330, 60, 260), (560, 96, 240)):
        for i in range(h):
            half = int(w * 0.5 * (1.0 - (1.0 - i / float(h)) ** 2))
            img.fill_rect(cx - half, 270 - h + i, half * 2, 1, rgba(10, 58, 76))
    hull, hole, glass = rgba(8, 30, 44), rgba(12, 44, 58), rgba(170, 216, 200)
    for x, y, w, h, c in ((180, 216, 210, 14, hull), (200, 230, 170, 22, hull), (228, 252, 112, 14, hull),
                          (296, 108, 6, 108, hull), (252, 146, 44, 4, hull), (240, 130, 4, 72, hull),
                          (300, 150, 70, 26, hole), (322, 170, 46, 10, hole)):
        img.fill_rect(x, y, w, h, c)
    for i in range(18):
        img.fill_rect(196 - i, 208 - i // 2, 6, 8 + i, hull)
    for wx, wy in ((214, 236), (252, 236), (300, 236), (340, 236), (232, 256), (282, 256)):
        img.fill_rect(wx, wy, 6, 6, glass)
    for x in range(BG_W):
        y = 316 + int(6 * math.sin(x * 0.03) + 3 * math.sin(x * 0.11))
        img.vline(x, y, BG_H - y, rgba(16, 72, 80))
    for kx in (34, 70, 128, 392, 470, 540, 592, 624):
        hk = rng.randrange(46, 110)
        for i in range(hk):
            sway = int(4 * math.sin(i * 0.16 + kx))
            img.fill_rect(kx + sway, 322 - i, 4, 1, rgba(20, 104, 92))
            if i % 9 == 0:
                img.fill_rect(kx + sway + (4 if (i // 9) % 2 else -4), 322 - i, 4, 2, rgba(34, 132, 108))
    for cx, col_c in ((112, rgba(228, 108, 128)), (386, rgba(244, 156, 96)), (560, rgba(168, 116, 232))):
        for dx, dy, w, h, cc in ((-2, 300, 4, 22, col_c), (-9, 304, 6, 5, darken(col_c, 20)),
                                 (4, 298, 6, 5, darken(col_c, 20)), (-6, 292, 4, 6, lighten(col_c, 30))):
            img.fill_rect(cx + dx, dy, w, h, cc)
    for _ in range(16):
        fx, fy = rng.randrange(280, 480), rng.randrange(96, 180)
        img.fill_rect(fx, fy, 4, 2, rgba(150, 224, 220))
        img.set(fx - 1, fy, rgba(150, 224, 220))
    for _ in range(22):
        _bubble(img, rng.randrange(16, BG_W - 16), rng.randrange(40, BG_H - 30), rng.randrange(2, 5))
    for _ in range(24):
        _sparkle(img, rng.randrange(20, BG_W - 20), rng.randrange(30, 220), rgba(190, 250, 240), 1)
    return img


def _gear(img, cx, cy, r, teeth, body, rim, hole):
    img.circle(cx, cy, r, body)
    for i in range(teeth):
        ang = i * math.tau / teeth
        img.fill_rect(int(cx + math.cos(ang) * (r + 5)) - 4, int(cy + math.sin(ang) * (r + 5)) - 4, 8, 8, body)
    img.ring(cx, cy, r - 5.0, r - 1.0, rim)
    img.circle(cx, cy, max(int(r * 0.28), 4), hole)
    img.ring(cx, cy, max(r * 0.55 - 2.0, 5.0), max(r * 0.55, 6.0), rim)
    for i in range(4):
        ang = i * math.pi / 2 + 0.4
        img.line(cx + math.cos(ang) * r * 0.3, cy + math.sin(ang) * r * 0.3,
                 cx + math.cos(ang) * r * 0.85, cy + math.sin(ang) * r * 0.85, rim)


def clockwork_background(theme):
    rng = random.Random("clockwork-foundry-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(20, 12, 18)), (0.3, rgba(48, 26, 24)), (0.58, rgba(92, 48, 32)),
                    (0.82, rgba(148, 78, 38)), (1.0, rgba(56, 28, 24))])
    for y in range(0, 210, 42):
        img.hline(0, y, BG_W, with_alpha(rgba(20, 10, 12), 150))
        for x in range(12 + (y // 42 % 2) * 20, BG_W, 40):
            img.fill_rect(x, y + 6, 2, 2, rgba(180, 120, 70))
    for cx, cy, r, teeth in ((110, 128, 78, 16), (208, 218, 46, 12), (540, 112, 64, 14), (470, 232, 36, 10)):
        _gear(img, cx, cy, r, teeth, rgba(38, 22, 24), rgba(112, 68, 40), rgba(18, 10, 12))
    for fx, fw, fh in ((300, 54, 96), (376, 40, 72), (254, 28, 50)):
        img.fill_rect(fx, 322 - fh, fw, fh, rgba(30, 14, 16))
        img.fill_rect(fx + 5, 322 - fh + 10, fw - 10, fh - 24, rgba(232, 122, 42))
        img.fill_rect(fx + 9, 322 - fh + 18, fw - 18, fh - 40, rgba(255, 196, 96))
        for by in range(322 - fh + 8, 310, 12):
            img.fill_rect(fx, by, fw, 3, rgba(30, 14, 16))
    for px, pw, ph in ((84, 20, 190), (114, 12, 150), (520, 24, 210), (478, 12, 150)):
        img.fill_rect(px, 322 - ph, pw, ph, rgba(34, 20, 22))
        img.fill_rect(px + 2, 322 - ph, 4, ph, rgba(76, 44, 34))
        for jy in range(322 - ph + 14, 320, 34):
            img.fill_rect(px - 2, jy, pw + 4, 5, rgba(104, 62, 38))
    for ax in (262, 406):
        img.fill_rect(ax, 96, 6, 172, rgba(26, 14, 16))
        img.fill_rect(ax + 1, 96, 2, 172, rgba(120, 76, 44))
        img.fill_rect(ax - 8, 84, 22, 12, rgba(60, 34, 28))
    img.fill_rect(0, 322, BG_W, BG_H - 322, rgba(24, 14, 16))
    img.fill_rect(0, 322, BG_W, 3, rgba(110, 68, 42))
    for gx in range(0, BG_W, 36):
        img.fill_rect(gx + 6, 330, 20, 3, rgba(12, 8, 10))
    for cx, cy, rx, ry in ((56, 84, 46, 16), (150, 54, 40, 14), (560, 70, 52, 16), (470, 130, 38, 12)):
        _blob(img, cx, cy, rx, ry, rgba(238, 214, 190), rgba(255, 238, 216), 62)
    for _ in range(54):
        sx, sy = rng.randrange(BG_W), rng.randrange(60, 300)
        img.blend(sx, sy, with_alpha(rgba(255, 208, 120) if rng.random() < 0.5 else rgba(255, 138, 54), rng.randrange(120, 240)))
    return img

def _leaf_blob(img, cx, cy, r, cols, rng):
    for _ in range(5):
        ox, oy = rng.randrange(-r, r + 1), rng.randrange(-r // 2, r // 2 + 1)
        img.circle(cx + ox, cy + oy, rng.randrange(max(r // 2, 3), r + 2), rng.choice(cols))


def canopy_background(theme):
    rng = random.Random("thornwood-canopy-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(46, 22, 62)), (0.26, rgba(112, 44, 74)), (0.5, rgba(206, 84, 62)),
                    (0.72, rgba(250, 148, 72)), (0.88, rgba(255, 204, 122)), (1.0, rgba(122, 62, 50))])
    _stars(img, rng, 44, 90, rgba(255, 226, 190), 0.1)
    for r, a in ((90, 10), (70, 16), (52, 24)):
        img.circle(420, 214, r, with_alpha(rgba(255, 232, 160), a), blend=True)
    img.circle(420, 214, 34, rgba(255, 238, 170), blend=True)
    img.circle(416, 210, 27, rgba(255, 248, 210), blend=True)
    for i in range(70):
        img.hline(0, 250 + i, BG_W, mix(rgba(150, 74, 84), rgba(92, 40, 62), i / 70.0))
    layers = ((rgba(108, 52, 74), 300, 3, 30), (rgba(78, 34, 58), 322, 5, 38), (rgba(46, 20, 40), 344, 7, 48))
    for col, base_y, count, size in layers:
        for i in range(count):
            cx = 30 + i * (BG_W // count) + rng.randrange(-14, 15)
            th = rng.randrange(int(size * 1.3), int(size * 2.1))
            img.fill_rect(cx - 4, base_y - th, 8, th, col)
            img.fill_rect(cx - 12, base_y - 4, 26, 6, col)
            _leaf_blob(img, cx, base_y - th, int(size * 0.5), (col, mix(col, rgba(240, 150, 70), 0.25)), rng)
    for mx, mh, mw in ((78, 86, 36), (548, 64, 28)):
        img.fill_rect(mx - 4, BG_H - 30 - mh, 8, mh, rgba(238, 214, 186))
        img.ellipse(mx, BG_H - 30 - mh, mw, mw * 0.55, rgba(214, 72, 64))
        img.ellipse(mx - mw * 0.3, BG_H - 30 - mh - mw * 0.2, mw * 0.4, mw * 0.22, rgba(250, 128, 88))
        for _ in range(4):
            img.circle(mx + rng.randrange(-mw + 6, mw - 6), BG_H - 30 - mh + rng.randrange(-8, 8), 2, rgba(255, 236, 200))
    for fx in range(0, BG_W, 26):
        h = 18 + rng.randrange(0, 16)
        img.fill_rect(fx, BG_H - h, 26, h, rgba(34, 16, 30))
    for vx in (36, 118, 232, 358, 452, 596):
        for i in range(rng.randrange(40, 110)):
            sway = int(5 * math.sin(i * 0.1 + vx))
            img.fill_rect(vx + sway, i, 3, 2, rgba(58, 28, 36) if i % 11 else rgba(170, 74, 48))
    for _ in range(36):
        lx, ly = rng.randrange(20, BG_W - 20), rng.randrange(70, BG_H - 40)
        img.fill_rect(lx, ly, 3, 2, rng.choice((rgba(244, 138, 56), rgba(255, 188, 84), rgba(190, 70, 52))))
    for _ in range(22):
        fx, fy = rng.randrange(16, BG_W - 16), rng.randrange(120, BG_H - 30)
        img.circle(fx, fy, 2, with_alpha(rgba(255, 236, 140), 90), blend=True)
        img.set(fx, fy, rgba(255, 250, 190))
    return img

def neon_background(theme):
    rng = random.Random("neon-rooftops-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(6, 4, 26)), (0.3, rgba(16, 10, 52)), (0.55, rgba(38, 16, 84)),
                    (0.78, rgba(92, 26, 112)), (1.0, rgba(18, 10, 44))])
    _stars(img, rng, 90, 140, rgba(210, 220, 255), 0.12)
    for r, a in ((76, 12), (58, 16), (44, 22)):
        img.circle(104, 66, r, with_alpha(rgba(120, 236, 255), a), blend=True)
    img.circle(104, 66, 30, rgba(214, 244, 255), blend=True)
    win_cols = (rgba(112, 240, 255), rgba(255, 110, 196), rgba(255, 214, 120))
    for col, base_y, step in ((rgba(24, 16, 68), 230, 46), (rgba(16, 10, 48), 260, 34), (rgba(8, 6, 28), 296, 30)):
        x = -10
        while x < BG_W:
            w = rng.randrange(step, step * 2)
            top = base_y - rng.randrange(50, 150)
            img.fill_rect(x, top, w, BG_H - top, col)
            if rng.random() < 0.5:
                img.fill_rect(x + w // 2 - 1, top - 14, 2, 14, col)
                img.set(x + w // 2, top - 15, rgba(255, 86, 180))
            for wy in range(top + 8, base_y - 8, 12):
                for wx in range(x + 5, x + w - 5, 9):
                    if rng.random() < 0.42:
                        img.fill_rect(wx, wy, 4, 5, with_alpha(rng.choice(win_cols), rng.randrange(120, 230)))
            if rng.random() < 0.3:
                sc = rgba(255, 72, 184) if rng.random() < 0.5 else rgba(72, 240, 255)
                img.fill_rect(x + 4, top + 14, max(w - 8, 4), 3, sc)
                img.fill_rect(x + 4, top + 20, max(w - 18, 8), 2, sc)
                img.ellipse(x + w // 2, top + 17, w // 2, 10, with_alpha(sc, 26), blend=True)
            x += w + rng.randrange(4, 16)
    dark = rgba(8, 6, 26)
    for rx, rw in ((40, 90), (170, 70), (290, 110), (440, 80), (560, 70)):
        img.fill_rect(rx, 318, rw, BG_H - 318, dark)
        img.fill_rect(rx - 3, 314, rw + 6, 5, mix(dark, rgba(120, 90, 220), 0.3))
        if rw > 76:
            img.fill_rect(rx + 12, 292, 22, 22, dark)
            img.fill_rect(rx + 10, 290, 26, 4, mix(dark, rgba(120, 90, 220), 0.3))
            img.vline(rx + 40, 266, 48, dark)
            img.set(rx + 40, 265, rgba(255, 72, 180))
    img.fill_rect(0, 316, BG_W, 2, with_alpha(rgba(255, 72, 184), 150))
    img.hline(0, 319, BG_W, with_alpha(rgba(80, 240, 255), 110))
    for _ in range(26):
        px, py = rng.randrange(10, BG_W - 10), rng.randrange(324, BG_H - 4)
        wc = rgba(255, 86, 190) if rng.random() < 0.5 else rgba(96, 240, 255)
        img.fill_rect(px, py, rng.randrange(6, 18), 1, with_alpha(wc, rng.randrange(50, 140)))
    for _ in range(120):
        rx, ry = rng.randrange(BG_W), rng.randrange(0, BG_H - 30)
        for i in range(rng.randrange(8, 22)):
            img.blend(rx - i // 3, ry + i, with_alpha(rgba(170, 220, 255), rng.randrange(40, 110)))
    return img

def _dune(img, base_y, amp, freq, phase, col, hi):
    for x in range(BG_W):
        y = int(base_y + amp * math.sin(x * freq + phase))
        img.vline(x, y, BG_H - y, col)
        img.set(x, y, hi)

def desert_background(theme):
    rng = random.Random("desert-caravan-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(16, 84, 112)), (0.22, rgba(42, 136, 138)), (0.46, rgba(158, 190, 148)),
                    (0.64, rgba(250, 196, 118)), (0.82, rgba(255, 148, 92)), (1.0, rgba(206, 108, 88))])
    _stars(img, rng, 40, 80, rgba(255, 244, 210), 0.12)
    for r, a in ((96, 12), (74, 18), (56, 26)):
        img.circle(430, 206, r, with_alpha(rgba(255, 226, 150), a), blend=True)
    img.circle(430, 206, 38, rgba(255, 232, 164), blend=True)
    img.circle(426, 202, 30, rgba(255, 248, 214), blend=True)
    for cx, cy, rx, ry, a in ((90, 78, 80, 7, 70), (250, 58, 110, 6, 54), (540, 96, 90, 6, 66)):
        img.ellipse(cx, cy, rx, ry, with_alpha(rgba(255, 236, 206), a), blend=True)
    far, mesa = rgba(196, 132, 100), mix(rgba(196, 132, 100), rgba(150, 92, 84), 0.4)
    for cx, by, half, h in ((92, 268, 78, 96), (188, 268, 46, 56), (566, 268, 66, 82)):
        for i in range(h):
            hw = int(i / float(h) * half)
            col = mix(lighten(far, 34), far, i / float(h))
            img.fill_rect(cx - hw, by - h + i, hw * 2 + 1, 1, col)
            if hw > 2:
                img.set(cx - hw + 2, by - h + i, mix(col, rgba(255, 240, 200), 0.45))
        img.fill_rect(cx - 2, by - h - 8, 4, 8, rgba(214, 150, 108))
    img.fill_rect(268, 214, 70, 58, mesa)
    for px, ph in ((318, 44), (334, 34), (492, 40), (506, 30)):
        for i in range(ph):
            img.fill_rect(px + int(3 * math.sin(i * 0.14 + px)), 276 - i, 3, 1, rgba(72, 46, 40))
        for k in range(5):
            ang = -2.4 + k * 0.55
            tx, ty = px + int(math.cos(ang) * 16), 276 - ph + int(math.sin(ang) * 9)
            img.line(px, 276 - ph + 2, tx, ty, rgba(40, 98, 76))
            img.ellipse(tx, ty, 7, 3, rgba(52, 116, 84))
    _dune(img, 282, 12, 0.014, 0.4, rgba(232, 164, 104), rgba(255, 206, 140))
    _dune(img, 302, 16, 0.02, 2.2, rgba(212, 138, 88), rgba(250, 190, 124))
    img.ellipse(330, 298, 46, 8, rgba(72, 184, 192), blend=True)
    img.ellipse(330, 297, 34, 5, rgba(140, 226, 226), blend=True)
    _dune(img, 326, 12, 0.024, 4.0, rgba(188, 112, 78), rgba(238, 170, 112))
    ink = rgba(70, 38, 44)
    for cx, cy in ((150, 318), (206, 314), (260, 318)):
        img.fill_rect(cx, cy - 8, 16, 6, ink)
        img.fill_rect(cx + 4, cy - 13, 5, 5, ink)
        img.fill_rect(cx + 7, cy - 15, 3, 3, ink)
        for lx in (cx + 2, cx + 8, cx + 13):
            img.vline(lx, cy - 2, 7, ink)
    img.fill_rect(176, 300, 5, 18, ink)
    for _ in range(70):
        img.hline(rng.randrange(BG_W), rng.randrange(314, BG_H - 4), rng.randrange(4, 14), with_alpha(rgba(255, 226, 176), rng.randrange(40, 110)))
    for _ in range(26):
        gx, gy = rng.randrange(10, BG_W - 10), rng.randrange(330, BG_H - 6)
        img.fill_rect(gx, gy - 4, 2, 5, rgba(96, 84, 48))
        img.fill_rect(gx - 3, gy - 6, 3, 3, rgba(118, 116, 60))
    return img
