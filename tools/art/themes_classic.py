"""Polished Mossy Ruins art: the reference look for the Kickback! series.

`mossy_solid_tile` paints weathered bricks with a bright moss cap, a cast
shadow under the moss lip, hanging strands, tiny flowers and damp patches.
`mossy_background` composes the 640x360 backdrop from layered pixel shapes:
night sky and stars, a glowing moon casting pale light shafts across the mist,
far ruins and arches with warm lit windows, hanging banners, nearer mossy
columns, ground silhouette, hanging vines, glowing mushrooms and fireflies.
Pure standard library; uses only the raster toolkit.
"""
import math
import random

from raster import darken, lighten
from themes_extra import _gradient, _sparkle, _stars
from raster import Image, rgba, with_alpha, mix

TILE = 32
BG_W, BG_H = 640, 360


def mossy_solid_tile(theme, mask, seed):
    rng = random.Random(seed)
    img = Image(TILE, TILE)
    base, shade_c, mortar, light = theme["base"], theme["shade"], theme["mortar"], theme["light"]
    outline = theme["outline"]
    for row in range(2):
        y0 = row * 16
        row_col = base if row == 0 else mix(base, shade_c, 0.3)
        img.fill_rect(0, y0, TILE, 16, row_col)
        img.hline(0, y0, TILE, mix(row_col, light, 0.55))
        img.hline(0, y0 + 1, TILE, mix(row_col, light, 0.2))
        img.hline(0, y0 + 14, TILE, mix(row_col, shade_c, 0.5))
        img.hline(0, y0 + 15, TILE, mortar)
        joint = 16 if row == 0 else 0
        img.vline(joint, y0, 15, mortar)
        img.vline((joint + 1) % TILE, y0 + 1, 13, mix(row_col, light, 0.28))
    # weathered brick face: damp patches, lichen speckles and hairline cracks
    for _ in range(9):
        px, py = rng.randrange(2, 28), rng.randrange(8, 27)
        patch = mix(img.get(px, py), shade_c, 0.26)
        img.fill_rect(px, py, rng.randrange(1, 4), rng.randrange(1, 3), patch)
    for _ in range(26):
        x, y = rng.randrange(TILE), rng.randrange(7, TILE)
        c = mix(img.get(x, y), shade_c if rng.random() < 0.6 else light, 0.38)
        img.set(x, y, c)
    for _ in range(3):
        lx, ly = rng.randrange(3, 28), rng.randrange(10, 27)
        img.set(lx, ly, mix(img.get(lx, ly), theme["cap_bump"], 0.45))
        if rng.random() < 0.5:
            img.set(lx + 1, ly, mix(img.get(lx + 1, ly), theme["cap_bump"], 0.32))
    for _ in range(2):
        cx, cy = rng.randrange(4, 24), rng.randrange(9, 25)
        img.set(cx, cy, mortar)
        img.set(cx + 1, cy + 1, mortar)
        if rng.random() < 0.55:
            img.set(cx + 1, cy, mix(light, base, 0.4))
        if rng.random() < 0.6:
            img.set(cx + 2, cy + 1, mix(mortar, base, 0.4))
    top_open, right_open, bottom_open, left_open = not (mask & 1), not (mask & 2), not (mask & 4), not (mask & 8)
    if top_open:
        img.hline(0, 0, TILE, outline)
        img.hline(0, 1, TILE, theme["cap_hi"] if mask & 14 else theme["cap"])
        img.fill_rect(0, 2, TILE, 3, theme["cap"])
        img.hline(0, 4, TILE, theme["cap_bump"])
        img.hline(0, 5, TILE, mix(theme["cap_bump"], theme["cap"], 0.45))
        # cool cast shadow on the brick face right under the moss lip
        for x in range(TILE):
            if rng.random() < 0.75:
                img.set(x, 6, mix(base, outline, 0.5))
                if rng.random() < 0.35:
                    img.set(x, 7, mix(base, outline, 0.3))
        for x in range(TILE):
            step = 5 + int(rng.random() * 2.2)
            roll = rng.random()
            if 4 <= x and (x % step in (0, 1)):
                img.set(x, 5, theme["cap_bump"])
                if roll < 0.4:
                    img.set(x, 6, theme["cap_bump"] if rng.random() < 0.5 else mix(theme["cap_bump"], base, 0.4))
            if roll < 0.16 and 3 <= x <= 28:
                img.set(x, 2, theme["cap_hi"])
            if roll > 0.86 and 3 <= x <= 28:
                # hanging moss strand with a bright tip
                length = 3 + rng.randrange(0, 5)
                strand = mix(theme["cap"], theme["shade"], 0.4)
                for i in range(length):
                    img.set(x, 5 + i, strand if i < length - 2 else theme["cap_bump"])
            if roll > 0.965 and 5 <= x <= 26:
                # tiny pale flower or amber bud tucked into the moss
                bud = rgba(255, 238, 176) if rng.random() < 0.5 else rgba(255, 198, 98)
                img.set(x, 3, bud)
                img.set(x + 1, 3, bud)
                img.set(x, 2, mix(theme["cap"], bud, 0.5))
    if bottom_open:
        img.hline(0, 27, TILE, mix(base, theme["bottom"], 0.5))
        img.hline(0, 28, TILE, mix(base, theme["bottom"], 0.7))
        img.fill_rect(0, 29, TILE, 2, theme["bottom"])
        img.hline(0, 31, TILE, outline)
        for x in range(2, TILE - 2, 3):
            roll = rng.random()
            if roll < 0.5:
                img.set(x, 27, theme["cap_bump"] if rng.random() < 0.55 else theme["cap"])
                if roll < 0.2:
                    img.set(x, 28, theme["cap_bump"])
                    img.set(x, 29, mix(theme["cap_bump"], theme["bottom"], 0.5))
    if left_open:
        img.vline(0, 0, TILE, outline)
        img.vline(1, 1, TILE - 2, mix(theme["side"], theme["light"], 0.4))
        img.vline(2, 2, TILE - 4, theme["side"])
        for y in range(8, 26, 3):
            if rng.random() < 0.25:
                img.set(1, y, mix(theme["side"], theme["cap_bump"], 0.45))
    if right_open:
        img.vline(TILE - 1, 0, TILE, outline)
        img.vline(TILE - 2, 1, TILE - 2, mix(base, shade_c, 0.7))
        img.vline(TILE - 3, 2, TILE - 4, mix(base, shade_c, 0.4))
        for y in range(8, 26, 3):
            if rng.random() < 0.25:
                img.set(TILE - 2, y, mix(shade_c, theme["cap_bump"], 0.4))
    if top_open and left_open:
        img.set(0, 0, (0, 0, 0, 0))
        img.set(1, 0, outline)
        img.set(0, 1, outline)
        img.set(1, 1, theme["cap"])
    if top_open and right_open:
        img.set(TILE - 1, 0, (0, 0, 0, 0))
        img.set(TILE - 2, 0, outline)
        img.set(TILE - 1, 1, outline)
        img.set(TILE - 2, 1, theme["cap"])
    if bottom_open and left_open:
        img.set(0, TILE - 1, (0, 0, 0, 0))
        img.set(1, TILE - 1, outline)
        img.set(0, TILE - 2, outline)
    if bottom_open and right_open:
        img.set(TILE - 1, TILE - 1, (0, 0, 0, 0))
        img.set(TILE - 2, TILE - 1, outline)
        img.set(TILE - 1, TILE - 2, outline)
    return img


def _lit_window(img, x, y, w, h):
    """A small warm window glowing in a ruin: amber panes with a soft halo."""
    img.circle(x + w // 2, y + h // 2, max(w, h) + 4, with_alpha(rgba(255, 176, 84), 22), blend=True)
    img.fill_rect(x, y, w, h, rgba(255, 188, 96))
    img.hline(x, y, w, rgba(255, 232, 168))
    img.vline(x, y, h, rgba(255, 222, 146))
    if h > 3:
        img.set(x + w // 2, y + h // 2, rgba(120, 66, 40))


def _banner(img, x, y, w, h, cloth, trim, emblem):
    """A worn banner hanging from the ruins: cloth, trim, emblem, swallowtail."""
    img.fill_rect(x - 1, y - 2, w + 2, 3, rgba(40, 30, 28))
    img.fill_rect(x, y + 1, w, h - 2, cloth)
    img.fill_rect(x, y + 1, 1, h - 2, trim)
    img.fill_rect(x + w - 1, y + 1, 1, h - 2, mix(cloth, rgba(0, 0, 0), 0.3))
    img.hline(x, y + 3, w, trim)
    img.fill_rect(x + w // 2 - 2, y + h // 2 - 2, 4, 4, emblem)
    img.set(x + w // 2, y + h // 2, mix(emblem, rgba(255, 240, 200), 0.6))
    # swallowtail: two dark notches cut into the lower corners
    notch = mix(cloth, rgba(8, 28, 38), 0.72)
    for i in range(4):
        half = 1 + i
        img.fill_rect(x, y + h - 3 - i, half, 1, notch)
        img.fill_rect(x + w - half, y + h - 3 - i, half, 1, notch)


def mossy_background(theme):
    """Hand-composed Mossy Ruins backdrop: moonlit ruins, lanterns, mist."""
    rng = random.Random("mossy-ruins-backdrop")
    img = Image(BG_W, BG_H)
    stops = [(0.0, rgba(6, 16, 28)), (0.34, rgba(12, 34, 48)), (0.62, rgba(22, 56, 62)), (0.84, rgba(38, 80, 74)), (1.0, rgba(52, 98, 82))]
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

    for _ in range(210):
        x, y = rng.randrange(BG_W), rng.randrange(0, int(BG_H * 0.55))
        alpha = rng.randrange(40, 170)
        img.blend(x, y, with_alpha(rgba(214, 240, 214), alpha))
        if rng.random() < 0.12:
            for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                img.blend(x + ox, y + oy, with_alpha(rgba(214, 240, 214), alpha // 3))
                img.blend(x + ox * 2, y + oy * 2, with_alpha(rgba(214, 240, 214), alpha // 5))

    mx, my = 478, 70
    for radius, alpha in ((110, 8), (96, 10), (84, 14), (72, 20), (62, 26)):
        img.circle(mx, my, radius, with_alpha(rgba(190, 232, 196), alpha), blend=True)
    img.circle(mx, my, 46, rgba(226, 242, 208), blend=True)
    img.circle(mx - 4, my - 4, 42, rgba(242, 252, 226), blend=True)
    img.circle(mx - 14, my + 10, 30, rgba(214, 234, 194), blend=True)
    for cx, cy, cr in ((-14, -8, 7), (10, 4, 9), (-4, 16, 5), (18, -14, 4), (-24, 6, 4)):
        img.circle(mx + cx, my + cy, cr, rgba(196, 220, 182, 110), blend=True)
        img.circle(mx + cx - 1, my + cy - 1, max(cr - 3, 1), rgba(232, 246, 212, 80), blend=True)

    # pale moon shafts slanting down-left through the mist
    for start, slope, width, alpha in ((430, 0.55, 26, 9), (474, 0.62, 16, 12), (506, 0.72, 34, 7)):
        for y in range(96, 320):
            x0 = int(start - y * slope)
            for x in range(max(0, x0), min(BG_W, x0 + width)):
                if (x + y) % 2 == 0:
                    img.blend(x, y, with_alpha(rgba(206, 240, 214), alpha))

    for cx, cy, rx, ry, alpha in ((430, 92, 120, 8, 34), (560, 58, 96, 6, 28), (330, 132, 150, 7, 22), (520, 150, 130, 6, 20)):
        img.ellipse(cx, cy, rx, ry, with_alpha(rgba(190, 226, 200), alpha), blend=True)
        img.ellipse(cx - rx * 0.25, cy - ry * 0.35, rx * 0.55, ry * 0.5, with_alpha(rgba(220, 240, 214), alpha // 2), blend=True)

    far = rgba(28, 68, 74)
    far_hi = mix(far, rgba(140, 190, 158), 0.22)
    for x, top, width in ((36, 268, 22), (58, 252, 26), (84, 238, 30), (114, 252, 26), (140, 268, 22)):
        img.fill_rect(x, top, width, BG_H - top, far)
        img.vline(x, top, BG_H - top, far_hi)
    img.fill_rect(30, 284, 140, 6, far_hi)
    img.fill_rect(38, 246, 22, 6, far)
    img.fill_rect(540, 214, 30, BG_H - 214, far)
    img.vline(540, 214, BG_H - 214, far_hi)
    img.fill_rect(534, 206, 42, 10, far)
    img.fill_rect(546, 236, 8, 12, rgba(14, 42, 52))
    img.fill_rect(558, 268, 8, 12, rgba(14, 42, 52))
    img.fill_rect(588, 250, 18, BG_H - 250, far)
    img.fill_rect(584, 244, 26, 8, far)
    # warm windows of far towers: someone still lives here
    _lit_window(img, 550, 228, 3, 4)
    _lit_window(img, 562, 250, 3, 4)
    _lit_window(img, 596, 262, 3, 4)
    _lit_window(img, 66, 264, 3, 4)
    _lit_window(img, 118, 268, 3, 4)
    _lit_window(img, 94, 250, 3, 4)
    for ax in range(190, 530, 56):
        img.fill_rect(ax, 300, 44, 6, far)
        img.ellipse(ax + 22, 306, 16, 22, far, blend=True)
        img.ellipse(ax + 22, 308, 12, 18, rgba(18, 48, 56), blend=True)
        if rng.random() < 0.5:
            _lit_window(img, ax + 21, 304, 2, 3)
    img.hline(190, 300, 340, far_hi)

    for band_y, alpha in ((276, 18), (284, 24), (292, 20), (300, 14)):
        img.fill_rect(0, band_y, BG_W, 4, with_alpha(rgba(150, 208, 176), alpha), blend=True)

    mid = rgba(16, 46, 54)
    mid_light = rgba(36, 78, 78)
    columns = ((0, 26, 96), (30, 14, 72), (132, 18, 84), (188, 30, 60))
    for bx, bw, bh in columns:
        img.fill_rect(bx, BG_H - bh, bw, bh, mid)
        img.fill_rect(bx - 3, BG_H - bh, bw + 6, 7, mid)
        img.vline(bx + 2, BG_H - bh + 8, bh - 8, mid_light)
        img.vline(bx + bw - 2, BG_H - bh + 8, bh - 8, rgba(8, 28, 36))
    for cx in range(0, 144, 12):
        img.fill_rect(cx, BG_H - 100, 6, 18, mid)
    img.fill_rect(146, BG_H - 112, 30, 8, mid)
    img.fill_rect(152, BG_H - 104, 6, 40, mid)
    img.fill_rect(164, BG_H - 104, 6, 40, mid)
    for cx in range(500, 640, 24):
        img.fill_rect(cx, BG_H - 92, 16, 92, mid)
        img.fill_rect(cx - 3, BG_H - 96, 22, 8, mid)
        img.fill_rect(cx + 12, BG_H - 88, 4, 88, mix(mid, rgba(120, 170, 140), 0.18))
    # tattered banners on the arch bridge
    _banner(img, 154, BG_H - 102, 9, 26, rgba(148, 70, 54), rgba(222, 170, 92), rgba(236, 196, 108))
    _banner(img, 166, BG_H - 96, 8, 22, rgba(70, 108, 104), rgba(222, 170, 92), rgba(236, 196, 108))
    for bx, bw, bh in columns:
        for moss_x in range(bx, bx + bw, 3):
            if rng.random() < 0.7:
                img.set(moss_x, BG_H - bh - 1, rgba(84, 148, 92))
                if rng.random() < 0.4:
                    img.set(moss_x, BG_H - bh - 2, rgba(112, 176, 104))

    near = rgba(8, 28, 38)
    for x in range(0, BG_W, 16):
        h = 18 + rng.randrange(0, 12)
        if rng.random() < 0.22:
            h += rng.randrange(6, 16)
        img.fill_rect(x, BG_H - h, 16, h, near)
    img.hline(0, BG_H - 20, BG_W, rgba(18, 48, 56))
    # old paving stones and grass tufts along the near ground
    for _ in range(26):
        gx = rng.randrange(4, BG_W - 12)
        gy = BG_H - rng.randrange(8, 36)
        img.fill_rect(gx, gy, rng.randrange(4, 9), 2, rgba(20, 46, 54))
        img.hline(gx, gy, rng.randrange(4, 9), rgba(34, 66, 68))
    for _ in range(80):
        gx, gy = rng.randrange(BG_W), BG_H - rng.randrange(6, 44)
        if rng.random() < 0.5:
            img.set(gx, gy, rgba(66, 122, 84))
            if rng.random() < 0.3:
                img.set(gx, gy - 1, rgba(96, 158, 98))
    # glowing mushrooms with a small teal cap glow
    for _ in range(16):
        gx, gy = rng.randrange(16, BG_W - 16), BG_H - rng.randrange(8, 34)
        img.circle(gx, gy - 4, 6, with_alpha(rgba(96, 208, 196), 26), blend=True)
        img.fill_rect(gx, gy - 4, 2, 4, rgba(206, 224, 198))
        img.fill_rect(gx - 2, gy - 6, 6, 3, rgba(104, 206, 186))
        img.set(gx - 1, gy - 6, rgba(196, 248, 232))
        img.set(gx, gy - 7, rgba(196, 248, 232))

    for vx in (48, 92, 176, 238, 312, 404, 438, 556, 604):
        length = rng.randrange(22, 68)
        col = rgba(52, 110, 82)
        hi = rgba(96, 162, 104)
        for i in range(length):
            sway = int(round(2.0 * math.sin((i + vx) * 0.22)))
            img.blend(vx + sway, i, col)
            if i % 7 == 3:
                side = 2 if (i // 7) % 2 == 0 else -2
                img.blend(vx + sway + side, i, hi)
                img.blend(vx + sway + side + (1 if side > 0 else -1), i + 1, hi)
            if i % 9 == 5:
                img.blend(vx + sway - 2, i, rgba(84, 146, 98))
        img.blend(vx, length, rgba(120, 188, 112))

    for _ in range(34):
        fx, fy = rng.randrange(20, BG_W - 20), rng.randrange(150, BG_H - 60)
        img.circle(fx, fy, 3, with_alpha(rgba(236, 250, 170), 26), blend=True)
        img.circle(fx, fy, 1.6, with_alpha(rgba(246, 255, 190), 60), blend=True)
        img.set(fx, fy, rgba(252, 255, 216))
    return img
# --- Sky Citadel -------------------------------------------------------------

def _cloud(img, cx, cy, rx, ry, body, top):
    img.ellipse(cx, cy, rx, ry, body, blend=True)
    img.ellipse(cx - rx * 0.3, cy - ry * 0.35, rx * 0.52, ry * 0.6, top, blend=True)
    img.ellipse(cx + rx * 0.34, cy - ry * 0.2, rx * 0.42, ry * 0.5, top, blend=True)


def _island(img, rng, cx, top_y, w, depth, rock, grass, tower=None):
    for i in range(depth):
        t = i / float(depth)
        half = int(w * 0.5 * (1.0 - t) ** 1.35)
        img.fill_rect(cx - half, top_y + i, half * 2 + 1, 1, mix(rock, darken(rock, 60), t))
    img.fill_rect(cx - w // 2 - 2, top_y - 4, w + 4, 5, grass)
    img.hline(cx - w // 2 - 2, top_y - 4, w + 4, lighten(grass, 50))
    for _ in range(w // 5):
        rx = cx - w // 2 + 3 + (rng.randrange(max(w - 6, 1)))
        img.fill_rect(rx, top_y + 1 + rng.randrange(0, max(depth // 2, 1)), 2, 2, darken(rock, 40))
    if tower is not None:
        tw, th, roof, lit = tower
        img.fill_rect(cx - tw // 2, top_y - 4 - th, tw, th, rgba(238, 226, 206))
        img.fill_rect(cx - tw // 2, top_y - 4 - th, 2, th, rgba(255, 246, 226))
        img.fill_rect(cx + tw // 2 - 2, top_y - 4 - th, 2, th, rgba(190, 170, 158))
        for i in range(tw // 2 + 5):
            half = int((i / float(tw // 2 + 5)) * (tw // 2 + 5))
            img.fill_rect(cx - half, top_y - 4 - th - (tw // 2 + 5) + i, half * 2 + 1, 1, roof)
        img.vline(cx, top_y - 4 - th - (tw // 2 + 5) - 8, 9, roof)
        img.fill_rect(cx + 1, top_y - 4 - th - (tw // 2 + 5) - 9, 6, 3, rgba(255, 120, 110))
        if lit:
            img.fill_rect(cx - 2, top_y - 4 - th + 8, 3, 5, rgba(255, 214, 120))
            img.fill_rect(cx - 2, top_y - 4 - th + 18, 3, 5, rgba(255, 214, 120))


def sky_background(theme):
    rng = random.Random("sky-citadel-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(34, 50, 128)), (0.22, rgba(76, 82, 166)), (0.46, rgba(158, 112, 172)),
                    (0.66, rgba(238, 144, 142)), (0.82, rgba(255, 190, 140)), (1.0, rgba(255, 220, 170))])
    _stars(img, rng, 60, 110, rgba(240, 240, 255), 0.12)
    # low sun with halo
    sx, sy = 470, 232
    for r, a in ((92, 10), (74, 14), (58, 20), (44, 26)):
        img.circle(sx, sy, r, with_alpha(rgba(255, 240, 190), a), blend=True)
    img.circle(sx, sy, 34, rgba(255, 248, 214), blend=True)
    img.circle(sx - 4, sy - 4, 28, rgba(255, 254, 236), blend=True)
    # high thin cloud streaks
    for cx, cy, rx, ry, a in ((120, 70, 110, 7, 60), (360, 54, 140, 6, 50), (560, 98, 100, 6, 64),
                              (220, 116, 90, 5, 46), (448, 146, 120, 5, 50)):
        img.ellipse(cx, cy, rx, ry, with_alpha(rgba(255, 224, 224), a), blend=True)
    # mid clouds
    for cx, cy, rx, ry in ((70, 188, 62, 16), (176, 152, 52, 13), (300, 206, 72, 16), (556, 178, 66, 15),
                           (614, 232, 50, 12), (404, 268, 54, 12)):
        _cloud(img, cx, cy, rx, ry, with_alpha(rgba(248, 168, 172), 150), with_alpha(rgba(255, 226, 214), 140))
    # distant floating islets (silhouettes)
    far_rock = with_alpha(rgba(150, 110, 150), 170)
    for cx, cy, w in ((96, 96, 40), (548, 118, 46), (250, 84, 28)):
        for i in range(10):
            half = int(w * 0.5 * (1.0 - i / 10.0) ** 1.3)
            img.fill_rect(cx - half, cy + i, half * 2 + 1, 1, far_rock)
        img.fill_rect(cx - w // 2, cy - 2, w, 3, with_alpha(rgba(210, 180, 190), 150))
    # near floating islands with citadel towers
    _island(img, rng, 128, 276, 104, 40, rgba(126, 92, 126), rgba(168, 196, 110),
            (16, 44, rgba(108, 66, 110), True))
    _island(img, rng, 532, 262, 86, 34, rgba(118, 86, 122), rgba(162, 190, 108),
            (14, 36, rgba(96, 60, 104), True))
    _island(img, rng, 330, 300, 62, 24, rgba(134, 98, 130), rgba(176, 200, 118), None)
    # waterfalls off the islands
    for wx, wy, wl in ((164, 282, 40), (566, 268, 34)):
        img.fill_rect(wx, wy, 3, wl, with_alpha(rgba(200, 232, 255), 170))
        img.fill_rect(wx, wy, 1, wl, with_alpha(rgba(255, 255, 255), 170))
        img.ellipse(wx + 1, wy + wl, 6, 4, with_alpha(rgba(230, 244, 255), 80), blend=True)
    # cloud sea along the bottom
    for cx in range(-10, BG_W + 30, 34):
        cy = BG_H - 16 - rng.randrange(0, 12)
        _cloud(img, cx, cy, 40 + rng.randrange(0, 14), 14, with_alpha(rgba(252, 190, 180), 170),
               with_alpha(rgba(255, 232, 220), 170))
    img.fill_rect(0, BG_H - 8, BG_W, 8, with_alpha(rgba(255, 214, 196), 190))
    # birds and sparkles
    for bx, by in ((236, 150), (262, 134), (214, 172), (380, 120)):
        img.fill_rect(bx, by, 2, 1, rgba(70, 48, 92))
        img.fill_rect(bx - 2, by - 1, 2, 1, rgba(70, 48, 92))
        img.fill_rect(bx + 2, by - 1, 2, 1, rgba(70, 48, 92))
    for _ in range(10):
        _sparkle(img, rng.randrange(30, BG_W - 30), rng.randrange(120, 250), rgba(255, 246, 210), 2)
    return img

