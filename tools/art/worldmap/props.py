"""World map decor props: an 8x3 sheet of 32px sprites, two per biome."""
import math

from raster import Image, with_alpha
from uikit import _Image
from .layout import PROPS_COLS, PROPS_ROWS, TILE

# --- Decor props: two themed 32x32 sprites per biome (8x3 atlas) ------------
SHADOW = (6, 16, 30, 90)

def _light(c, amount):
    return (min(255, c[0] + amount), min(255, c[1] + amount), min(255, c[2] + amount))


def _sh(img, x, y, h):
    img.fill_rect(x - h, y, h * 2, 2, SHADOW, True)

def _tree(img, x, y, leaf, dark, hi, trunk):
    _sh(img, x, y, 7); img.fill_rect(x - 1, y - 8, 3, 8, trunk); img.set(x - 1, y - 8, _light(trunk, 36))
    img.circle(x, y - 15, 7, dark); img.circle(x - 1, y - 16, 5, leaf); img.fill_rect(x - 4, y - 21, 3, 2, hi)

def _bush(img, x, y, leaf, dark, hi, berry):
    _sh(img, x, y, 8); img.circle(x, y - 4, 6, dark); img.circle(x - 2, y - 6, 4, leaf); img.circle(x + 3, y - 5, 4, leaf)
    for bx, by in ((-3, -8), (2, -9), (4, -4), (-1, -3)):
        img.fill_rect(x + bx, y + by, 2, 2, berry if (bx + by) % 2 else hi)

def _crystal(img, x, y, col, hi, dark, h):
    _sh(img, x, y, 8)
    for ox, hh, ww in ((-5, h - 5, 3), (4, h - 7, 3), (0, h - 1, 4)):
        img.fill_rect(x + ox - ww, y - 3, ww * 2, 3, dark)
        for i in range(hh):
            half = max(1, int(ww * (1.0 - i / float(hh))))
            img.fill_rect(x + ox - half, y - 3 - i, half * 2, 1, col); img.set(x + ox - half, y - 3 - i, hi)
        img.set(x + ox, y - 3 - hh, (255, 255, 255))

def _mushroom(img, x, y, cap, cap_hi, spot, stem):
    _sh(img, x, y, 6); img.fill_rect(x - 2, y - 7, 4, 7, stem); img.set(x - 2, y - 7, _light(stem, 30))
    img.ellipse(x, y - 9, 7, 4, cap); img.ellipse(x - 2, y - 10, 4, 2, cap_hi)
    for bx, by in ((-4, -10), (1, -12), (4, -9)):
        img.fill_rect(x + bx, y + by, 2, 2, spot)

def _pine(img, x, y, dark, mid, hi, snow):
    _sh(img, x, y, 7); img.fill_rect(x - 1, y - 5, 3, 5, (92, 62, 44))
    for i, w in ((0, 8), (4, 6), (8, 4)):
        img.fill_rect(x - w, y - 8 - i, w * 2, 5, dark); img.fill_rect(x - w, y - 8 - i, w, 2, mid); img.fill_rect(x - w + 1, y - 8 - i, w - 2, 1, snow)
    img.fill_rect(x - 1, y - 15, 2, 2, hi)

def _column(img, x, y, stone, dark, hi, flag):
    _sh(img, x, y, 8); img.fill_rect(x - 6, y - 4, 12, 4, dark); img.fill_rect(x - 4, y - 22, 8, 18, stone)
    img.fill_rect(x - 4, y - 22, 2, 18, hi); img.fill_rect(x + 2, y - 22, 2, 18, dark); img.fill_rect(x - 6, y - 24, 12, 2, hi); img.rect(x - 4, y - 20, 8, 4, dark)
    if flag is not None:
        img.fill_rect(x - 1, y - 31, 2, 8, stone); img.fill_rect(x, y - 31, 9, 5, flag)

def _cloud(img, x, y, base, shade):
    img.ellipse(x, y - 12, 11, 5, shade); img.circle(x - 5, y - 13, 5, base); img.circle(x + 1, y - 15, 6, base); img.circle(x + 6, y - 12, 4, base); img.fill_rect(x - 6, y - 15, 4, 2, (255, 255, 255))

def _brazier(img, x, y, metal, dark, glow, hot):
    _sh(img, x, y, 7); img.fill_rect(x - 5, y - 12, 2, 8, dark); img.fill_rect(x + 3, y - 12, 2, 8, dark)
    img.fill_rect(x - 8, y - 14, 16, 3, metal); img.fill_rect(x - 6, y - 15, 12, 2, dark); img.fill_rect(x - 4, y - 21, 8, 6, glow); img.fill_rect(x - 2, y - 24, 4, 4, glow); img.fill_rect(x - 1, y - 20, 3, 4, hot); img.set(x - 2, y - 26, hot)

def _coral(img, x, y, col, dark, hi):
    _sh(img, x, y, 7); img.fill_rect(x - 2, y - 10, 4, 10, dark); img.fill_rect(x - 1, y - 10, 2, 10, col)
    for ox, oy, w, h in ((-6, -16, 3, 7), (4, -19, 3, 10), (-2, -20, 3, 6)):
        img.fill_rect(x + ox, y + oy, w, h, col); img.fill_rect(x + ox, y + oy, w, 2, hi)
    img.fill_rect(x - 8, y - 18, 3, 3, col); img.fill_rect(x + 6, y - 21, 3, 3, col)

def _mast(img, x, y, wood, wood_d, sail, sail_d):
    _sh(img, x, y, 8); img.fill_rect(x - 2, y - 24, 4, 24, wood); img.fill_rect(x - 2, y - 24, 1, 24, _light(wood, 30))
    img.fill_rect(x - 10, y - 21, 20, 2, wood_d); img.fill_rect(x + 2, y - 20, 8, 9, sail); img.fill_rect(x + 2, y - 20, 8, 2, sail_d)
    img.fill_rect(x - 9, y - 19, 7, 7, sail_d); img.fill_rect(x - 9, y - 19, 7, 2, sail); img.fill_rect(x - 1, y - 27, 6, 3, (196, 74, 68))

def _gear(img, x, y, metal, dark, hi, post):
    _sh(img, x, y, 7); img.fill_rect(x - 2, y - 12, 4, 12, post); img.fill_rect(x - 2, y - 12, 1, 12, _light(post, 30)); img.circle(x, y - 17, 7, dark)
    for i in range(8):
        img.fill_rect(x + int(round(math.cos(i * 0.785) * 8)) - 1, y - 18 + int(round(math.sin(i * 0.785) * 8)), 3, 3, metal)
    img.circle(x, y - 17, 5, metal); img.circle(x, y - 17, 2, dark); img.fill_rect(x - 3, y - 21, 2, 2, hi)

def _pipe(img, x, y, metal, dark, hi, steam):
    _sh(img, x, y, 8); img.fill_rect(x - 7, y - 16, 5, 16, metal); img.fill_rect(x - 7, y - 16, 1, 16, hi); img.fill_rect(x - 7, y - 18, 16, 5, metal)
    img.fill_rect(x - 7, y - 18, 16, 1, hi); img.fill_rect(x + 5, y - 18, 4, 8, dark); img.fill_rect(x - 9, y - 6, 9, 2, dark); img.fill_rect(x - 9, y - 15, 9, 2, dark)
    img.circle(x + 8, y - 22, 3, steam); img.circle(x + 4, y - 25, 2, steam); img.set(x - 4, y - 10, dark)

def _lamp(img, x, y, pole, glow, hot, halo):
    _sh(img, x, y, 5); img.fill_rect(x - 1, y - 20, 2, 20, pole); img.fill_rect(x - 4, y - 23, 8, 2, pole)
    img.circle(x, y - 20, 7, with_alpha(halo, 60), True); img.fill_rect(x - 3, y - 22, 6, 5, glow); img.fill_rect(x - 1, y - 21, 2, 3, hot)

def _sign(img, x, y, dark, glow, hot):
    _sh(img, x, y, 6); img.fill_rect(x - 1, y - 14, 3, 14, dark); img.fill_rect(x - 8, y - 26, 17, 12, dark); img.rect(x - 7, y - 25, 15, 10, glow)
    img.fill_rect(x - 4, y - 22, 8, 2, glow); img.fill_rect(x - 4, y - 18, 6, 2, hot); img.fill_rect(x - 2, y - 28, 3, 3, glow)

def _palm(img, x, y, trunk, trunk_d, leaf, leaf_d):
    _sh(img, x, y, 8)
    for i in range(6):
        img.fill_rect(x - 2 + int(round(math.sin(i * 0.55) * 2.2)), y - 4 - i * 3, 4, 3, trunk if i % 2 else trunk_d)
    top = y - 23
    for ox, oy, w in ((-9, -2, 8), (2, -2, 8), (-6, 3, 6), (1, 3, 6)):
        img.fill_rect(x + ox, top + oy, w, 3, leaf if oy < 0 else leaf_d); img.fill_rect(x + ox, top + oy, w, 1, leaf)
    img.fill_rect(x - 1, top + 2, 2, 2, (110, 70, 40)); img.fill_rect(x + 3, top + 2, 2, 2, (110, 70, 40))

def _cactus(img, x, y, green, dark, hi, flower):
    _sh(img, x, y, 7); img.fill_rect(x - 4, y - 18, 8, 18, green); img.fill_rect(x - 4, y - 18, 2, 18, hi); img.fill_rect(x + 2, y - 18, 2, 18, dark)
    img.fill_rect(x - 9, y - 13, 5, 3, green); img.fill_rect(x - 9, y - 17, 3, 7, green); img.fill_rect(x + 4, y - 10, 6, 3, green); img.fill_rect(x + 7, y - 15, 3, 8, green)
    img.fill_rect(x - 1, y - 21, 3, 3, flower); img.set(x, y - 22, (255, 240, 170))
    for sy in (-16, -10, -4):
        img.set(x - 3, y + sy, dark); img.set(x + 3, y + sy, hi)

def _props():
    out = []

    def add(fn, *args):
        cell = _Image(TILE, TILE)
        fn(cell, 16, 29, *args)
        out.append(cell)

    add(_tree, (86, 154, 84), (48, 100, 64), (156, 214, 120), (92, 62, 44))       # 0 mossy
    add(_bush, (92, 160, 88), (52, 104, 66), (188, 232, 150), (236, 110, 120))
    add(_crystal, (120, 226, 244), (226, 252, 255), (64, 132, 190), 15)           # 1 crystal
    add(_mushroom, (120, 136, 230), (188, 200, 255), (236, 246, 255), (200, 210, 236))
    add(_tree, (150, 74, 60), (86, 40, 40), (255, 146, 60), (64, 42, 36))         # 2 ember
    add(_brazier, (150, 104, 74), (76, 48, 40), (255, 140, 52), (255, 228, 130))
    add(_pine, (64, 112, 122), (96, 158, 166), (206, 240, 250), (240, 250, 255))  # 3 frozen
    add(_crystal, (190, 232, 252), (255, 255, 255), (120, 172, 214), 14)
    add(_column, (236, 228, 204), (178, 170, 152), (255, 252, 238), (255, 206, 86))  # 4 sky
    add(_cloud, (246, 250, 255), (206, 220, 240))
    add(_coral, (226, 116, 124), (150, 62, 86), (255, 190, 176))                  # 5 galleon
    add(_mast, (128, 90, 58), (82, 56, 42), (232, 220, 190), (176, 162, 132))
    add(_gear, (206, 158, 82), (104, 78, 54), (244, 206, 130), (98, 86, 80))      # 6 clockwork
    add(_pipe, (152, 138, 120), (86, 80, 82), (206, 192, 168), (216, 224, 232))
    add(_tree, (228, 132, 48), (164, 84, 40), (255, 186, 84), (108, 70, 44))      # 7 thornwood
    add(_mushroom, (196, 76, 64), (240, 132, 96), (255, 236, 210), (232, 214, 184))
    add(_sign, (34, 34, 62), (255, 96, 200), (255, 224, 250))                     # 8 neon
    add(_lamp, (44, 46, 78), (92, 232, 255), (224, 252, 255), (92, 232, 255))
    add(_palm, (156, 118, 70), (108, 80, 50), (72, 168, 112), (46, 122, 92))      # 9 desert
    add(_cactus, (78, 154, 106), (44, 104, 76), (146, 208, 142), (244, 132, 132))
    return out


def make_props():
    sheet = Image(PROPS_COLS * TILE, PROPS_ROWS * TILE)
    for i, cell in enumerate(_props()):
        sheet.blit(cell, (i % PROPS_COLS) * TILE, (i // PROPS_COLS) * TILE, blend=False)
    return sheet
