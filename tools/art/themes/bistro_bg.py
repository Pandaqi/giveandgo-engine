"""Hand-composed 640x360 backdrops for the three cozy bistro themes:
the Mosslight Bistro greenhouse cafe, the Hearthspice tavern kitchen and the
Moonpetal Patisserie twilight bakery. Pure standard library; uses only the
raster toolkit and the shared theme helpers in `.extra`.
"""
import math
import random

from raster import Image, rgba, with_alpha, mix, darken, lighten
from .extra import BG_H, BG_W, _gradient, _sparkle, _stars


def _beam(img, x0, y0, width, length, col, alpha, slope=0.42):
    for i in range(length):
        x = x0 + int(i * slope)
        img.fill_rect(x, y0 + i, width, 1, with_alpha(col, alpha), blend=True)
        img.fill_rect(x + width // 3, y0 + i, max(width // 3, 1), 1, with_alpha(col, alpha // 2), blend=True)


def _vine(img, rng, x, y, length, leaf, leaf_hi, sway=2.0, step=3):
    for i in range(length):
        ox = int(round(math.sin(i * 0.16 + x) * sway))
        img.blend(x + ox, y + i, darken(leaf, 20))
        if i % step == 0:
            side = 1 if (i // step) % 2 == 0 else -1
            lx, ly = x + ox + side * 2, y + i
            img.blend(lx, ly, leaf)
            img.blend(lx + side, ly, leaf)
            img.blend(lx + side, ly - 1, leaf_hi)
            img.blend(lx, ly + 1, darken(leaf, 30))
        if rng.random() < 0.05:
            img.blend(x + ox + 2, y + i, leaf_hi)


def _lantern(img, x, y, body, glow_col, size=4, glow=34):
    img.vline(x, y - 14, 14, rgba(54, 42, 48))
    img.ellipse(x + 0.5, y + size, size * 3.4, size * 3.4, with_alpha(glow_col, glow), blend=True)
    img.ellipse(x + 0.5, y + size, size * 1.9, size * 2.2, with_alpha(glow_col, glow + 18), blend=True)
    img.fill_rect(x - size, y - 1, size * 2 + 1, size * 2 + 2, body)
    img.fill_rect(x - size + 1, y, size * 2 - 1, size * 2 - 2, lighten(body, 70))
    img.fill_rect(x - size + 2, y + 1, 2, size + 2, (255, 248, 214, 255))
    img.hline(x - size - 1, y - 2, size * 2 + 3, darken(body, 70))
    img.hline(x - size - 1, y + size * 2 + 1, size * 2 + 3, darken(body, 70))
    img.vline(x, y + size * 2 + 2, 2, darken(body, 70))


def _treetop(img, rng, cx, base_y, r, body, hi, shade=None):
    shade = shade or darken(body, 30)
    img.ellipse(cx, base_y - r * 0.7, r * 1.1, r, shade, blend=True)
    img.ellipse(cx - r * 0.2, base_y - r * 0.82, r * 0.92, r * 0.84, body, blend=True)
    img.ellipse(cx - r * 0.38, base_y - r * 1.05, r * 0.62, r * 0.52, hi, blend=True)
    for _ in range(int(r * 0.5)):
        tx = rng.randint(int(cx - r), int(cx + r))
        ty = rng.randint(int(base_y - r * 1.6), int(base_y - r * 0.2))
        img.blend(tx, ty, with_alpha(hi if rng.random() < 0.5 else shade, 90))


def _hanging_pot(img, x, y, kind, metal, hi, size=7):
    for i in range(0, 10, 2):
        img.set(x, y - 10 + i, rgba(70, 52, 46))
    if kind == "pan":
        img.circle(x, y + size, size, darken(metal, 40))
        img.circle(x, y + size, size - 1.5, metal)
        img.ellipse(x - size * 0.3, y + size * 0.6, size * 0.34, size * 0.3, hi)
        img.rect(x - 2, y - 2, 4, 6, darken(metal, 50))
        img.hline(x - size, y + size * 2 - 1, size * 2 + 1, rgba(42, 28, 28))
    else:
        img.fill_rect(x - size, y + 2, size * 2 + 1, size + 5, darken(metal, 45))
        img.fill_rect(x - size + 1, y + 3, size * 2 - 1, size + 2, metal)
        img.hline(x - size + 2, y + 4, size * 2 - 5, hi)
        img.hline(x - size - 1, y + 2, size * 2 + 3, hi)
        img.fill_rect(x - size + 2, y + size + 5, size * 2 - 3, 2, darken(metal, 80))


def _jar(img, x, y, w, h, glass, cap, glow=None):
    if glow is not None:
        img.ellipse(x + w / 2.0, y + h / 2.0, w * 1.5, h * 1.3, with_alpha(glow, 36), blend=True)
    img.fill_rect(x, y + 3, w, h - 3, darken(glass, 34))
    img.fill_rect(x + 1, y + 2, w - 2, h - 3, glass)
    img.fill_rect(x + 2, y + 4, 2, max(h - 7, 1), lighten(glass, 70))
    img.fill_rect(x - 1, y, w + 2, 4, cap)
    img.hline(x - 1, y, w + 2, lighten(cap, 40))
    if glow is not None:
        img.fill_rect(x + 2, y + h - 5, max(w - 4, 1), 3, glow)


# --- Mosslight Bistro --------------------------------------------------------
def mosslight_background(theme):
    rng = random.Random("mosslight-bistro-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(56, 96, 92)), (0.22, rgba(96, 138, 110)), (0.48, rgba(170, 184, 122)),
                    (0.7, rgba(238, 210, 150)), (0.86, rgba(150, 150, 96)), (1.0, rgba(74, 82, 62))])
    # warm sun through the glass roof
    for r, a in ((92, 12), (66, 18), (44, 26)):
        img.ellipse(452, 62, r, r, with_alpha(rgba(255, 240, 190), a), blend=True)
    img.ellipse(452, 62, 30, 30, with_alpha(rgba(255, 246, 208), 190), blend=True)
    img.ellipse(452, 62, 20, 20, rgba(255, 252, 234), blend=True)
    # distant garden treetops seen through the glass
    for cx, by, r in ((40, 250, 46), (112, 252, 60), (204, 248, 42), (292, 252, 54), (384, 250, 44),
                      (470, 252, 58), (556, 248, 48), (620, 252, 52)):
        _treetop(img, rng, cx, by, r, rgba(88, 132, 92), rgba(142, 180, 116), rgba(58, 98, 78))
    for cx, by, r in ((76, 286, 70), (240, 292, 62), (420, 290, 66), (588, 288, 74)):
        _treetop(img, rng, cx, by, r, rgba(68, 112, 82), rgba(120, 162, 104), rgba(44, 82, 68))
    # sunbeams slanting through the roof
    for x0, w in ((150, 46), (300, 40), (430, 54)):
        _beam(img, x0, 54, w, 250, rgba(255, 240, 180), 20, 0.36)
    # glass roof: mullions above the timber ridge
    roof, glint = rgba(66, 50, 44), rgba(196, 216, 178)
    img.fill_rect(0, 0, BG_W, 10, rgba(58, 44, 42))
    img.hline(0, 10, BG_W, rgba(120, 104, 76))
    for x in range(24, BG_W, 58):
        img.vline(x, 10, 42, roof)
        img.vline(x + 1, 12, 38, rgba(112, 96, 72))
    img.fill_rect(0, 44, BG_W, 4, glint)
    img.fill_rect(0, 48, BG_W, 8, roof)
    img.hline(0, 49, BG_W, rgba(132, 112, 80))
    img.hline(0, 55, BG_W, rgba(42, 30, 28))
    # timber pillars with little arch brackets between the bays
    for px in (26, 158, 318, 478, 610):
        img.fill_rect(px, 56, 9, 250, roof)
        img.vline(px + 1, 56, 250, rgba(118, 98, 70))
        img.vline(px + 7, 56, 250, rgba(42, 30, 28))
        img.fill_rect(px - 3, 56, 15, 7, darken(roof, 14))
        img.hline(px - 3, 56, 15, rgba(146, 122, 82))
        img.fill_rect(px - 4, 250, 17, 8, roof)
        img.hline(px - 4, 250, 17, rgba(142, 118, 80))
    for bx in (40, 172, 332, 492):
        for i in range(20):
            img.fill_rect(bx + int(i * 0.8), 63 + int((20 - i) * 0.4), 3, 2, rgba(70, 54, 46))
    # chalkboard menu on the middle wall
    img.fill_rect(206, 92, 112, 64, rgba(86, 66, 48))
    img.fill_rect(210, 96, 104, 56, rgba(42, 50, 50))
    img.rect(206, 92, 112, 64, rgba(54, 40, 34))
    img.hline(210, 96, 104, rgba(120, 152, 128))
    img.ellipse(236, 128, 13, 6, with_alpha(rgba(238, 232, 204), 200), blend=True)
    img.hline(226, 127, 21, rgba(238, 232, 204))
    for px, py in ((230, 118), (232, 114), (240, 118), (238, 113)):
        img.set(px, py, rgba(238, 232, 204))
    for line_y, w in ((108, 30), (116, 22), (140, 44), (148, 34)):
        img.hline(258, line_y, w, with_alpha(rgba(230, 226, 200), 170))
    # shelves with jars on the side bays
    for sx, sw in ((66, 74), (504, 82)):
        img.fill_rect(sx, 150, sw, 5, rgba(102, 76, 54))
        img.hline(sx, 150, sw, rgba(164, 128, 84))
        img.fill_rect(sx + 6, 156, 4, 8, rgba(64, 46, 38))
        img.fill_rect(sx + sw - 12, 156, 4, 8, rgba(64, 46, 38))
        for i, jx in enumerate(range(sx + 7, sx + sw - 12, 13)):
            _jar(img, jx, 136 + (i % 2) * 4, 8, 13 - (i % 2) * 4,
                 rgba(170, 210, 180) if i % 2 else rgba(232, 198, 140), rgba(150, 110, 72),
                 rgba(255, 214, 120) if i % 3 == 0 else None)
    # copper pans hanging from a rail on the right bay
    img.fill_rect(524, 92, 56, 3, rgba(64, 46, 40))
    _hanging_pot(img, 536, 98, "pan", rgba(206, 126, 66), rgba(255, 196, 130), 6)
    _hanging_pot(img, 556, 98, "pot", rgba(196, 116, 62), rgba(255, 190, 124), 5)
    _hanging_pot(img, 572, 98, "pan", rgba(214, 134, 70), rgba(255, 200, 134), 4)
    # hanging vines from the roof beam
    leaf, leaf_hi = rgba(86, 150, 88), rgba(156, 206, 112)
    for vx, length in ((60, 84), (96, 52), (184, 110), (260, 64), (352, 96), (436, 56), (512, 122), (586, 78), (630, 48)):
        _vine(img, rng, vx, 56, length, leaf, leaf_hi, 2.2 + (vx % 3) * 0.4)
    # paper lanterns
    for lx, ly, body in ((120, 96, rgba(244, 190, 104)), (286, 86, rgba(250, 208, 128)),
                         (452, 84, rgba(244, 186, 108)), (374, 122, rgba(250, 202, 122))):
        _lantern(img, lx, ly, body, rgba(255, 224, 140), 4, 30)
    # cafe counter band across the bottom
    img.fill_rect(0, 304, BG_W, 56, rgba(88, 66, 54))
    img.hline(0, 304, BG_W, rgba(196, 154, 100))
    img.fill_rect(0, 308, BG_W, 4, rgba(122, 88, 64))
    for x in range(0, BG_W, 40):
        img.vline(x, 312, 48, rgba(64, 46, 42))
        img.hline(x + 4, 320, 30, with_alpha(rgba(160, 120, 82), 90))
    # potted plants and glowing mushrooms at the bottom corners
    for px, flip in ((22, 1), (618, -1)):
        img.fill_rect(px - 12, 282, 24, 20, rgba(150, 100, 68))
        img.fill_rect(px - 14, 264, 28, 6, rgba(186, 128, 82))
        for i in range(6):
            ang = math.radians(-150 + i * 24)
            lx, ly = px + flip * math.cos(ang) * 12, 264 + math.sin(ang) * 12
            img.ellipse(lx, ly, 8, 3.5, rgba(72, 132, 84), blend=True)
            img.set(int(lx), int(ly) - 1, rgba(150, 204, 118))
        img.fill_rect(px - 1, 240, 2, 24, rgba(70, 118, 80))
        img.ellipse(px - 8, 244, 6, 3, rgba(88, 154, 96), blend=True)
        img.ellipse(px + 8, 250, 6, 3, rgba(88, 154, 96), blend=True)
    for mx, my, r in ((52, 332, 5), (88, 340, 3), (598, 334, 5), (562, 342, 3)):
        img.ellipse(mx, my + r, r * 2.4, r * 1.4, with_alpha(rgba(120, 236, 226), 40), blend=True)
        img.fill_rect(mx - 1, my, 2, r + 2, rgba(228, 240, 216))
        img.ellipse(mx, my, r, r * 0.62, rgba(112, 226, 216))
        img.ellipse(mx - 1, my - 1, r * 0.5, r * 0.3, rgba(220, 252, 248))
    # pollen and fireflies drifting through the light
    for _ in range(46):
        fx, fy = rng.randrange(20, BG_W - 20), rng.randrange(80, 300)
        col = rgba(255, 244, 190) if rng.random() < 0.6 else rgba(214, 246, 204)
        img.blend(fx, fy, with_alpha(col, rng.randrange(70, 190)))
    for _ in range(7):
        _sparkle(img, rng.randrange(30, BG_W - 30), rng.randrange(90, 240), rgba(255, 246, 206), 2)
    return img


# --- Hearthspice Kitchen -----------------------------------------------------
def hearth_background(theme):
    rng = random.Random("hearthspice-kitchen-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(34, 22, 28)), (0.24, rgba(76, 38, 32)), (0.5, rgba(140, 68, 40)),
                    (0.72, rgba(214, 124, 58)), (0.86, rgba(246, 170, 86)), (1.0, rgba(82, 42, 32))])
    # warm sunset window with distant hills (right bay)
    wx, wy, ww, wh = 396, 78, 132, 150
    img.fill_rect(wx - 8, wy - 8, ww + 16, wh + 16, rgba(54, 34, 30))
    img.fill_rect(wx - 4, wy - 4, ww + 8, wh + 8, rgba(96, 58, 44))
    for y in range(wh):
        t = y / float(wh - 1)
        img.hline(wx, wy + y, ww, mix(rgba(250, 214, 140), rgba(236, 120, 64), t ** 0.8))
    img.ellipse(wx + ww * 0.62, wy + 96, 34, 34, with_alpha(rgba(255, 238, 170), 90), blend=True)
    img.ellipse(wx + ww * 0.62, wy + 96, 22, 22, rgba(255, 242, 186), blend=True)
    for cx, by, r in ((wx + 20, wy + wh, 46), (wx + 68, wy + wh + 6, 40), (wx + 118, wy + wh, 52)):
        img.ellipse(cx, by, r * 1.2, r, rgba(132, 76, 54), blend=True)
        img.ellipse(cx - r * 0.2, by - r * 0.25, r * 0.9, r * 0.66, rgba(168, 98, 60), blend=True)
    img.fill_rect(wx + ww // 2 - 3, wy, 6, wh, rgba(54, 34, 30))
    img.fill_rect(wx, wy + wh // 2 - 2, ww, 5, rgba(54, 34, 30))
    img.vline(wx + ww // 2 - 2, wy, wh, rgba(126, 84, 60))
    # light shafts from the window across the kitchen
    for x0, w in ((420, 20), (462, 16)):
        _beam(img, x0, 120, w, 190, rgba(255, 214, 140), 22, -0.52)
    # brick wall backdrop (subtle mortar lines)
    wall = rgba(92, 48, 40)
    for row, y in enumerate(range(64, 300, 14)):
        img.hline(0, y, BG_W, with_alpha(darken(wall, 22), 70))
        for x in range(10 if row % 2 else 24, BG_W, 44):
            img.vline(x, y, 14, with_alpha(darken(wall, 22), 46))
    # timber beam across the top
    img.fill_rect(0, 0, BG_W, 16, rgba(44, 28, 26))
    img.hline(0, 16, BG_W, rgba(118, 82, 54))
    img.hline(0, 20, BG_W, with_alpha(rgba(0, 0, 0, 255), 70))
    for bx in range(0, BG_W, 52):
        img.fill_rect(bx + 8, 18, 16, 12, rgba(52, 32, 28))
        img.fill_rect(bx + 8, 18, 3, 12, rgba(122, 86, 56))
    # stone hearth on the left
    img.fill_rect(30, 96, 148, 208, rgba(74, 44, 40))
    img.hline(30, 96, 148, rgba(148, 108, 78))
    for row, y in enumerate(range(104, 300, 18)):
        img.hline(30, y, 148, rgba(44, 26, 28))
        for x in range(40 + (row % 2) * 18, 172, 36):
            img.vline(x, y, 18, rgba(44, 26, 28))
            img.hline(x + 2, y + 2, 22, with_alpha(rgba(174, 126, 88), 70))
    arch_x, arch_y, arch_w, arch_h = 62, 150, 84, 130
    img.fill_rect(arch_x, arch_y, arch_w, arch_h, rgba(26, 16, 18))
    img.ellipse(arch_x + arch_w // 2, arch_y, arch_w // 2, arch_w // 2, rgba(26, 16, 18))
    img.rect(arch_x - 4, arch_y, arch_w + 8, arch_h, rgba(108, 74, 56))
    for i in range(arch_w // 2 + 6):
        ang = math.pi + i * math.pi / (arch_w // 2 + 5)
        img.set(int(arch_x + arch_w // 2 + math.cos(ang) * (arch_w // 2 + 4)),
                int(arch_y + math.sin(ang) * (arch_w // 2 + 4)), rgba(108, 74, 56))
    # fire glow and flames
    fx, fy = arch_x + arch_w // 2, arch_y + arch_h - 16
    for r, a in ((56, 26), (40, 38), (26, 54)):
        img.ellipse(fx, fy - 14, r, int(r * 0.8), with_alpha(rgba(255, 150, 60), a), blend=True)
    # layered teardrop flames: wide glowing tongues with a bright heart
    for i in range(15):
        px = fx - 28 + i * 4 + rng.randrange(0, 2)
        h = rng.randrange(20, 48)
        base_y = fy + 12
        for k in range(h):
            t = k / float(h)
            half = int((1.0 - t) ** 0.72 * 4.6) + (1 if t < 0.3 else 0)
            if half >= 2 and (k % 7 == 3):
                half -= 1
            col = mix(rgba(255, 224, 132), rgba(232, 86, 36), min(1.0, t * 1.15 + 0.06))
            img.fill_rect(px - half, base_y - k, half * 2 + 1, 1, with_alpha(col, 222), blend=True)
        img.set(px, base_y - h, (255, 246, 196, 255))
    for i in range(7):
        px = fx - 13 + i * 4
        hh = rng.randrange(9, 21)
        for k in range(hh):
            half = max(1, int((1.0 - k / float(hh)) * 2.6))
            img.fill_rect(px - half, fy + 10 - k, half * 2 + 1, 1, rgba(255, 246, 190, 235))
    img.fill_rect(fx - 34, fy + 2, 68, 10, rgba(64, 32, 26))
    img.fill_rect(fx - 28, fy + 4, 54, 5, rgba(128, 58, 34))
    img.hline(fx - 30, fy + 3, 60, rgba(214, 112, 48))
    for _ in range(22):
        img.blend(fx + rng.randrange(-60, 60), rng.randrange(110, 260),
                  with_alpha(rgba(255, 190, 96), rng.randrange(90, 220)))
    # mantel shelf with jars above the hearth
    img.fill_rect(24, 86, 160, 8, rgba(64, 40, 32))
    img.hline(24, 86, 160, rgba(188, 136, 86))
    for i, jx in enumerate(range(36, 168, 22)):
        _jar(img, jx, 64 + (i % 2) * 5, 11, 18 - (i % 2) * 5,
             rgba(220, 178, 112) if i % 2 == 0 else rgba(178, 206, 170), rgba(128, 88, 62),
             (255, 200, 110, 255) if i % 3 == 0 else None)
    # hanging copper rack across the middle
    img.fill_rect(226, 60, 160, 4, rgba(58, 38, 32))
    img.hline(226, 60, 160, rgba(142, 100, 66))
    for px, kind, size in ((246, "pan", 8), (282, "pot", 6), (318, "pan", 7), (352, "pot", 6), (378, "pan", 6)):
        _hanging_pot(img, px, 68, kind, rgba(210, 128, 66), rgba(255, 200, 136), size)
    # herb bundles and garlic braids hanging from the beam
    for hx, hy in ((206, 28), (232, 34), (410, 30), (444, 24), (612, 34)):
        img.vline(hx, 18, hy - 10, rgba(54, 36, 30))
        img.ellipse(hx, hy + 8, 8, 12, with_alpha(rgba(84, 132, 76), 200), blend=True)
        img.ellipse(hx - 2, hy + 4, 4, 7, with_alpha(rgba(128, 172, 92), 200), blend=True)
        img.set(hx, hy + 20, rgba(214, 170, 100))
        img.set(hx, hy + 23, rgba(184, 134, 78))
    # shelves with jars and bottles on the right wall below the window
    for sy in (248, 280):
        img.fill_rect(392, sy, 208, 5, rgba(62, 40, 32))
        img.hline(392, sy, 208, rgba(170, 120, 78))
        img.fill_rect(400, sy + 5, 4, 10, rgba(44, 30, 26))
        img.fill_rect(588, sy + 5, 4, 10, rgba(44, 30, 26))
        for i, jx in enumerate(range(408, 588, 17)):
            col = rgba(214, 170, 108) if i % 3 == 0 else (rgba(150, 196, 170) if i % 3 == 1 else rgba(208, 126, 84))
            _jar(img, jx, sy - 17 + (i % 2) * 4, 9, 17 - (i % 2) * 4, col, rgba(124, 82, 58),
                 (255, 208, 124, 255) if i % 4 == 1 else None)
    # bottom wooden counter with a bread basket and vegetables
    img.fill_rect(0, 304, BG_W, 56, rgba(76, 46, 34))
    img.hline(0, 304, BG_W, rgba(204, 146, 86))
    img.fill_rect(0, 308, BG_W, 4, rgba(120, 76, 48))
    for x in range(0, BG_W, 46):
        img.vline(x, 312, 48, rgba(48, 28, 24))
        img.hline(x + 6, 324, 32, with_alpha(rgba(158, 108, 64), 80))
    img.fill_rect(40, 286, 54, 20, rgba(122, 78, 46))
    img.hline(40, 286, 54, rgba(186, 132, 78))
    for i in range(5):
        img.vline(46 + i * 10, 290, 14, rgba(88, 54, 36))
    for i in range(4):
        bx = 46 + i * 11
        img.ellipse(bx + 4, 282, 8, 7, rgba(214, 158, 92))
        img.ellipse(bx + 2, 280, 4, 3, rgba(244, 200, 128))
        img.set(bx + 4, 275, rgba(92, 118, 66))
    img.ellipse(560, 294, 20, 15, rgba(214, 116, 56))
    img.ellipse(556, 289, 11, 8, rgba(244, 160, 84))
    img.fill_rect(558, 276, 4, 6, rgba(86, 112, 62))
    img.ellipse(600, 298, 9, 8, rgba(188, 72, 64))
    img.ellipse(598, 295, 4, 3, rgba(244, 138, 116))
    # rising embers and warm dust motes
    for _ in range(40):
        ex, ey = rng.randrange(20, BG_W - 20), rng.randrange(60, 300)
        col = rgba(255, 208, 128) if rng.random() < 0.55 else rgba(255, 168, 90)
        img.blend(ex, ey, with_alpha(col, rng.randrange(70, 190)))
    for _ in range(5):
        _sparkle(img, rng.randrange(40, BG_W - 60), rng.randrange(110, 240), rgba(255, 228, 168), 2)
    return img


# --- Moonpetal Patisserie ----------------------------------------------------
def moon_background(theme):
    rng = random.Random("moonpetal-patisserie-backdrop")
    img = Image(BG_W, BG_H)
    _gradient(img, [(0.0, rgba(18, 16, 52)), (0.26, rgba(44, 34, 96)), (0.52, rgba(92, 64, 136)),
                    (0.74, rgba(168, 112, 164)), (0.88, rgba(226, 164, 184)), (1.0, rgba(62, 40, 88))])
    _stars(img, rng, 120, 210, rgba(236, 226, 255), 0.18)
    mx, my = 484, 68
    for r, a in ((72, 10), (58, 16), (46, 24)):
        img.circle(mx, my, r, with_alpha(rgba(214, 220, 255), a), blend=True)
    img.circle(mx, my, 34, rgba(240, 236, 252))
    img.circle(mx - 6, my - 6, 28, rgba(252, 248, 255))
    for cx, cy, cr in ((-9, -5, 5), (10, 9, 6), (-2, 14, 4), (14, -9, 3)):
        img.circle(mx + cx, my + cy, cr, rgba(206, 196, 236, 110), blend=True)
    # distant dreamy towers
    for cx, by, r in ((60, 272, 48), (160, 276, 40), (300, 272, 46), (420, 276, 42), (560, 272, 50)):
        _treetop(img, rng, cx, by, r, rgba(66, 50, 116), rgba(104, 82, 158), rgba(44, 32, 86))
    # three tall arched windows with starry night views
    for wx, ww in ((64, 116), (260, 120), (456, 120)):
        wy, wh = 104, 156
        frame = rgba(226, 204, 236)
        img.fill_rect(wx - 6, wy - 6, ww + 12, wh + 10, rgba(54, 38, 86))
        img.ellipse(wx + ww // 2.0, wy, ww * 0.56, ww * 0.56, rgba(54, 38, 86))
        img.fill_rect(wx, wy, ww, wh, rgba(30, 26, 78))
        img.ellipse(wx + ww // 2.0, wy, ww * 0.5, ww * 0.5, rgba(36, 30, 88))
        for _ in range(16):
            sx = wx + rng.randrange(8, ww - 8)
            sy = wy - int(ww * 0.36) + rng.randrange(4, wh - 30)
            img.set(sx, sy, with_alpha(rgba(246, 240, 255), rng.randrange(120, 230)))
        img.ellipse(wx + ww * 0.64, wy + 24, 16, 16, with_alpha(rgba(250, 244, 212), 220), blend=True)
        img.ellipse(wx + ww * 0.64 - 5, wy + 19, 14, 14, rgba(40, 32, 92), blend=True)
        for colx in (wx + ww // 3, wx + 2 * ww // 3):
            img.fill_rect(colx - 2, wy - int(ww * 0.42), 4, wh, frame)
        img.fill_rect(wx, wy + wh // 2 - 2, ww, 4, frame)
        img.vline(wx + ww // 3 - 3, wy - int(ww * 0.4), wh, rgba(184, 158, 214))
        img.hline(wx + 2, wy + wh - 4, ww - 4, rgba(120, 92, 166))
    # pastel columns between the windows
    for px in (0, 196, 396, 588):
        img.fill_rect(px, 44, 22, 264, rgba(178, 158, 204))
        img.fill_rect(px + 2, 44, 5, 264, rgba(226, 208, 236))
        img.fill_rect(px + 17, 44, 5, 264, rgba(126, 102, 164))
        img.fill_rect(px - 4, 44, 30, 9, rgba(206, 186, 226))
        img.hline(px - 4, 44, 30, rgba(244, 232, 250))
    # star light strings across the top
    for x in range(0, BG_W, 4):
        y = int(24 + 12 * math.sin(x * 0.018) + 6 * math.sin(x * 0.045 + 1.2))
        img.set(x, y, rgba(84, 62, 122))
        if x % 28 == 8:
            sy = y + 8
            for dy in range(0, sy - y - 2, 2):
                img.set(x, y + dy, rgba(84, 62, 122))
            col = (255, 228, 170) if (x // 28) % 2 else (255, 176, 224)
            img.ellipse(x, sy + 3, 6, 6, with_alpha(rgba(col[0], col[1], col[2]), 70), blend=True)
            for dx, dy in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
                img.set(x + dx, sy + 3 + dy, rgba(col[0], col[1], col[2]))
            img.set(x, sy + 3, rgba(255, 250, 232))
    # crystal chandelier hanging in the middle
    cx, cy = 320, 66
    img.vline(cx, 0, cy - 12, rgba(96, 74, 140))
    img.ellipse(cx, cy + 6, 30, 10, with_alpha(rgba(190, 236, 255), 40), blend=True)
    img.hline(cx - 22, cy - 6, 45, rgba(214, 198, 240))
    for i, (dx, drop) in enumerate(((-22, 12), (-12, 20), (0, 26), (12, 20), (22, 12))):
        img.vline(cx + dx, cy - 6, drop, rgba(196, 178, 230))
        col = rgba(180, 240, 255) if i % 2 == 0 else rgba(252, 196, 244)
        img.ellipse(cx + dx, cy - 6 + drop + 3, 5, 7, with_alpha(col, 90), blend=True)
        img.ellipse(cx + dx, cy - 4 + drop, 2.4, 4.4, col)
        img.set(cx + dx - 1, cy - 5 + drop, (255, 255, 250, 255))
    img.ellipse(cx, cy - 8, 6, 6, rgba(244, 226, 255))
    # glass cake domes on the side walls
    for sx, sy, flip in ((40, 172, 1), (520, 150, -1)):
        img.ellipse(sx + 6 * flip, sy + 36, 34, 8, with_alpha(rgba(255, 200, 232), 40), blend=True)
        img.fill_rect(sx - 20, sy + 26, 46, 5, rgba(236, 214, 234))
        img.hline(sx - 20, sy + 26, 46, (255, 246, 252, 255))
        img.fill_rect(sx - 12, sy + 31, 30, 5, rgba(180, 152, 206))
        img.ellipse(sx + 3, sy + 10, 20, 18, with_alpha(rgba(226, 240, 255), 36), blend=True)
        img.fill_rect(sx - 10, sy + 12, 26, 13, rgba(248, 196, 220))
        img.fill_rect(sx - 10, sy + 12, 26, 4, rgba(255, 236, 246))
        img.fill_rect(sx - 8, sy + 21, 22, 4, rgba(214, 152, 196))
        img.set(sx + 3, sy + 6, (255, 250, 232, 255))
        for i in range(20):
            ang = math.pi + i * math.pi / 19
            img.set(int(sx + 3 + math.cos(ang) * 21), int(sy + 22 + math.sin(ang) * 19), rgba(222, 210, 244))
        img.fill_rect(sx + 1, sy - 3, 5, 5, rgba(248, 232, 200))
    # hanging moonpetal vines
    leaf, leaf_hi = rgba(88, 120, 160), rgba(150, 190, 196)
    for vx, length in ((34, 70), (120, 42), (236, 64), (352, 40), (464, 58), (556, 80), (618, 44)):
        _vine(img, rng, vx, 14, length, leaf, leaf_hi, 2.0, 4)
    # bottom mist band and glowing moonpetal garden
    img.fill_rect(0, 300, BG_W, 60, rgba(52, 36, 86))
    for y in range(286, 316):
        t = (y - 286) / 30.0
        img.fill_rect(0, y, BG_W, 1, with_alpha(rgba(214, 172, 224), int(26 * (1.0 - abs(t - 0.5) * 2))), blend=True)
    for fx, fy, r in ((44, 314, 9), (92, 328, 6), (548, 318, 8), (598, 330, 6), (320, 334, 5)):
        img.ellipse(fx, fy, r * 3.0, r * 2.4, with_alpha(rgba(252, 168, 244), 40), blend=True)
        img.fill_rect(fx - 1, fy, 2, 14, rgba(82, 120, 138))
        for i in range(5):
            ang = -math.pi / 2 + i * math.tau / 5.0
            px, py = fx + math.cos(ang) * r * 0.8, fy - 4 + math.sin(ang) * r * 0.8
            img.ellipse(px, py, r * 0.62, r * 0.5, rgba(242, 156, 228))
            img.ellipse(px - 1, py - 1, r * 0.3, r * 0.24, (255, 222, 250, 255))
        img.ellipse(fx, fy - 4, r * 0.4, r * 0.34, (255, 232, 152, 255))
    for _ in range(46):
        px, py = rng.randrange(16, BG_W - 16), rng.randrange(40, BG_H - 20)
        col = rgba(255, 188, 244) if rng.random() < 0.5 else rgba(236, 226, 255)
        img.blend(px, py, with_alpha(col, rng.randrange(70, 190)))
    for _ in range(7):
        _sparkle(img, rng.randrange(30, BG_W - 30), rng.randrange(90, 280), rgba(255, 232, 250), 2)
    return img
