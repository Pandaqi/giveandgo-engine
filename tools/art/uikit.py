"""Pixel UI kit for Kickback!: crafted nine-patch textures and pixel icons.

Pure standard library. Outputs:
- core/ui/art/          panel, seat card, signpost plate, ribbon, speech bubble
                        and its tail (tintable pure-white detail pixels)
- core/ui/art/buttons/  indigo and gold button states
- core/ui/art/icons/    keycap, checkbox, spinner arrows, marker arrow, spark

UiKit tints the pure-white pixels to any accent, player or mode colour at
runtime, so one texture serves every colour in the game.
"""
import math
import os

from raster import Image, rgba, with_alpha, darken, lighten

OUT_DIR = os.path.join("core", "ui", "art")
BUTTON_DIR = os.path.join(OUT_DIR, "buttons")
ICON_DIR = os.path.join(OUT_DIR, "icons")

# Logical screen size in map pixels (the world map image uses the same size).
MAP_W, MAP_H = 1280, 720

DARK = (5, 6, 14, 242)
WHITE = (255, 255, 255, 255)


class _Image(Image):
    """Image that also accepts (r, g, b) tuples (alpha 255)."""

    @staticmethod
    def _c(c):
        return c if len(c) == 4 else (c[0], c[1], c[2], 255)

    def set(self, x, y, c):
        Image.set(self, x, y, self._c(c))

    def blend(self, x, y, c):
        Image.blend(self, x, y, self._c(c))

    def fill_rect(self, x, y, w, h, c, blend=False):
        Image.fill_rect(self, x, y, w, h, self._c(c), blend)


def _mix3(a, b, t):
    return (int(a[0] + (b[0] - a[0]) * t), int(a[1] + (b[1] - a[1]) * t), int(a[2] + (b[2] - a[2]) * t), 255)


def _mix(a, b, t):
    if len(a) == 3 or len(b) == 3:
        return _mix3(a, b, t)
    return rgba(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t)


def _notch_corners(img, corner=3):
    """Removes pixels from the four corners so boxes read as pixel-rounded."""
    for i in range(corner):
        for j in range(corner - i):
            for x, y in ((i, j), (img.w - 1 - i, j), (i, img.h - 1 - j), (img.w - 1 - i, img.h - 1 - j)):
                img.set(x, y, (0, 0, 0, 0))


def _bolt(img, x, y, size=2):
    """A small dark-set rivet with a tintable white centre."""
    for dy in range(-1, size + 1):
        for dx in range(-1, size + 1):
            img.set(x + dx, y + dy, DARK)
    for dy in range(size):
        for dx in range(size):
            img.set(x + dx, y + dy, WHITE)


# --- Nine-patch surfaces -----------------------------------------------------

def _panel():
    """Crafted overlay panel: chamfered, tintable rim with corner rivets."""
    img = _Image(48, 48)
    body = rgba(15, 17, 36, 250)
    hi, lo = rgba(32, 37, 70, 250), rgba(8, 9, 22, 250)
    for y in range(48):
        for x in range(48):
            edge = min(x, y, 47 - x, 47 - y)
            if edge < 2:
                img.set(x, y, DARK)
            elif edge == 2:
                img.set(x, y, WHITE)
            elif edge == 3:
                img.set(x, y, rgba(255, 255, 255, 110))
            else:
                col = body
                if y <= 8:
                    col = _mix(body, hi, (8 - y) / 6.0)
                elif y >= 40:
                    col = _mix(body, lo, (y - 40) / 6.0)
                img.set(x, y, col)
    # Thin inner rule, lighter on top, darker at the bottom.
    for x in range(6, 42):
        img.set(x, 5, _mix(body, hi, 0.75))
        img.set(x, 42, lo)
    for y in range(6, 42):
        img.set(5, y, _mix(body, hi, 0.35))
        img.set(42, y, _mix(body, lo, 0.5))
    for bx, by in ((7, 7), (39, 7), (7, 39), (39, 39)):
        _bolt(img, bx, by)
    _notch_corners(img, 5)
    return img


def _card():
    """Open seat card: soft dark fill, top ribbon bar and corner brackets."""
    img = _Image(44, 44)
    base = rgba(11, 13, 28, 185)
    top = rgba(24, 28, 56, 205)
    low = rgba(7, 8, 19, 200)
    for y in range(44):
        for x in range(44):
            col = base
            if y <= 10:
                col = _mix(top, base, (y - 2) / 8.0)
            elif y >= 34:
                col = _mix(base, low, (y - 34) / 8.0)
            img.set(x, y, col)
    # Side hairline in faint tintable white so the fill reads as a frame.
    for y in range(6, 38):
        img.set(2, y, rgba(255, 255, 255, 42))
        img.set(41, y, rgba(255, 255, 255, 42))
        img.set(3, y, rgba(255, 255, 255, 18))
        img.set(40, y, rgba(255, 255, 255, 18))
    # Top bar + corner brackets (all pure white: tinted to the seat colour).
    for x in range(4, 40):
        img.set(x, 2, WHITE)
        img.set(x, 3, rgba(255, 255, 255, 200))
        img.set(x, 4, rgba(255, 255, 255, 70))
    for y in range(2, 11):
        for x in (2, 3, 40, 41):
            img.set(x, y, WHITE if x in (2, 41) else rgba(255, 255, 255, 190))
    # Small lower corner feet.
    for x in range(3, 8):
        img.set(x, 40, rgba(255, 255, 255, 150))
        img.set(43 - x, 40, rgba(255, 255, 255, 150))
    for y in range(36, 41):
        img.set(3, y, rgba(255, 255, 255, 120))
        img.set(40, y, rgba(255, 255, 255, 120))
    _notch_corners(img, 5)
    return img


def _plate():
    """Hanging name board for the world map landmarks (chamfered, riveted)."""
    img = _Image(48, 40)
    body = rgba(17, 15, 32, 236)
    hi, lo = rgba(36, 31, 60, 240), rgba(9, 8, 20, 240)
    for y in range(40):
        for x in range(48):
            edge = min(x, y, 47 - x, 39 - y)
            if edge == 0:
                img.set(x, y, DARK)
            elif edge == 1:
                img.set(x, y, WHITE)
            elif edge == 2:
                img.set(x, y, rgba(255, 255, 255, 75))
            else:
                col = body
                if y <= 9:
                    col = _mix(body, hi, (9 - y) / 7.0)
                elif y >= 32:
                    col = _mix(body, lo, (y - 32) / 6.0)
                img.set(x, y, col)
    # Inner pinstripe that hints at a carved board.
    for x in range(8, 40):
        img.set(x, 5, rgba(255, 255, 255, 46))
        img.set(x, 34, rgba(0, 0, 0, 90))
    for bx, by in ((7, 7), (39, 7)):
        _bolt(img, bx, by)
    _notch_corners(img, 4)
    return img


def _ribbon():
    """Swallowtail accent ribbon: pure white body with shaded folds.

    UiKit tints it to any colour; text on top uses the dark ink colour.
    """
    w, h, notch = 56, 28, 9
    img = _Image(w, h)
    cy = (h - 1) * 0.5

    def inside(x, y):
        if y < 3 or y > 24:
            return False
        d = abs(y - cy)
        if x < notch and d < notch - x - 0.5:
            return False
        if x >= w - notch and d < notch - (w - 1 - x) - 0.5:
            return False
        return True

    for y in range(h):
        for x in range(w):
            if inside(x, y):
                if y >= 21:
                    col = rgba(176, 176, 176, 255)
                elif y >= 19:
                    col = rgba(224, 224, 224, 255)
                elif not inside(x, y - 1):
                    col = rgba(255, 255, 255, 255)
                elif not inside(x, y + 1):
                    col = rgba(196, 196, 196, 255)
                else:
                    col = rgba(246, 246, 246, 255)
                img.set(x, y, col)
    # Dark outline around the silhouette.
    for y in range(h):
        for x in range(w):
            if inside(x, y):
                continue
            near = any(inside(x + dx, y + dy) for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            if near:
                img.set(x, y, DARK)
    return img


def _bubble():
    """Speech bubble for tutorial hints above a player's head."""
    img = _Image(32, 32)
    body = rgba(12, 14, 32, 234)
    for y in range(32):
        for x in range(32):
            edge = min(x, y, 31 - x, 31 - y)
            if edge == 0:
                img.set(x, y, DARK)
            elif edge <= 2:
                img.set(x, y, WHITE)
            elif edge == 3:
                img.set(x, y, rgba(255, 255, 255, 70))
            else:
                col = body
                if y <= 8:
                    col = _mix(rgba(26, 30, 58, 236), body, (y - 4) / 4.0)
                img.set(x, y, col)
    _notch_corners(img, 5)
    return img


def _bubble_tail():
    """Small downward pointer, tinted with the bubble rim colour."""
    img = _Image(14, 10)
    halves = [5, 5, 4, 4, 3, 2, 2, 1, 1, 0]
    for y, half in enumerate(halves):
        for x in range(7 - half, 7 + half):
            img.set(x, y, WHITE)
    for y in range(10):
        for x in range(14):
            if img.get(x, y)[3] != 0:
                continue
            near = False
            for dx, dy in ((-1, 0), (1, 0), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 14 and 0 <= ny < 10 and img.get(nx, ny)[3] != 0:
                    near = True
            if near:
                img.set(x, y, DARK)
    return img


# --- Buttons -----------------------------------------------------------------

def _button(body, border, press=False, hover=False, accent=None):
    img = _Image(40, 28)
    for y in range(28):
        for x in range(40):
            edge = min(x, y, 39 - x, 27 - y)
            if edge == 0:
                img.set(x, y, DARK)
            elif edge == 1:
                img.set(x, y, border)
            else:
                col = body
                if press:
                    if y <= 5:
                        col = darken(body, 22)
                    elif y >= 22:
                        col = darken(body, 8)
                else:
                    if y == 2:
                        col = lighten(body, 52)
                    elif y == 3:
                        col = lighten(body, 26)
                    elif 22 <= y <= 24:
                        col = darken(body, 34)
                    elif y == 25:
                        col = darken(body, 60)
                img.set(x, y, col)
    if hover and not press:
        for cx, cy in ((3, 3), (36, 3), (3, 24), (36, 24)):
            img.set(cx, cy, lighten(border, 70))
        if accent is not None:
            img.set(12, 2, accent)
            img.set(27, 2, accent)
    if press:
        for x in range(4, 36):
            img.set(x, 5, rgba(0, 0, 0, 70))
    _notch_corners(img, 3)
    return img


def _keycap():
    img = _Image(24, 24)
    for y in range(24):
        for x in range(24):
            edge = min(x, y, 23 - x, 23 - y)
            if edge == 0:
                img.set(x, y, rgba(4, 5, 12, 245))
            elif edge == 1:
                if y <= 2:
                    img.set(x, y, rgba(214, 224, 250, 255))
                elif x <= 2:
                    img.set(x, y, rgba(170, 182, 216, 255))
                else:
                    img.set(x, y, rgba(84, 94, 138, 255))
            else:
                if y >= 18:
                    img.set(x, y, rgba(26, 30, 56, 255))
                elif y >= 16:
                    img.set(x, y, rgba(58, 66, 104, 255))
                else:
                    img.set(x, y, rgba(42, 48, 86, 255))
    _notch_corners(img, 2)
    return img


def _check_box(on):
    img = _Image(16, 16)
    for y in range(16):
        for x in range(16):
            edge = min(x, y, 15 - x, 15 - y)
            if edge == 0:
                img.set(x, y, DARK)
            elif edge == 1:
                img.set(x, y, rgba(150, 164, 212, 255) if on else rgba(84, 94, 134, 255))
            elif edge == 2:
                img.set(x, y, rgba(40, 46, 82, 255))
            else:
                img.set(x, y, rgba(22, 25, 48, 255))
    if on:
        gold, hi = rgba(255, 198, 70, 255), rgba(255, 240, 178, 255)
        for px, py in ((4, 8), (5, 9), (6, 10), (7, 11), (8, 12), (9, 11), (10, 10), (11, 9), (12, 8), (13, 7), (14, 6)):
            img.set(px, py, gold)
            img.set(px, py - 1, hi if px > 8 else gold)
        for px, py in ((5, 10), (6, 11), (7, 12), (8, 13), (9, 12), (10, 11), (11, 10), (12, 9), (13, 8)):
            img.set(px, py, darken(gold, 60))
    else:
        img.set(5, 5, rgba(64, 72, 116, 255))
        img.set(6, 5, rgba(64, 72, 116, 255))
        img.set(5, 6, rgba(64, 72, 116, 255))
    _notch_corners(img, 2)
    return img


def _spin_arrows():
    """UpDown spinner texture: top half is the up arrow, bottom half the down."""
    img = _Image(20, 24)
    for half, tip in ((0, 2), (12, 21)):
        mid = half + 6
        for i in range(6):
            w = max(1, i)
            y = tip + (i if half == 0 else -i)
            x0, x1 = 10 - w, 10 + w - 1
            for x in range(max(0, x0 - 1), min(20, x1 + 2)):
                img.set(x, y, DARK)
        for i in range(6):
            w = max(1, i)
            y = tip + (i if half == 0 else -i)
            for x in range(10 - w, 10 + w):
                img.set(x, y, rgba(206, 216, 244, 255) if i < 3 else rgba(150, 162, 204, 255))
    return img


def _icon_arrow():
    """Right-pointing selection marker (pure white, tinted at runtime)."""
    img = _Image(16, 16)
    # Crisp triangle pointing right, centred in the 16 px canvas: the menu
    # marker sits left of the selected entry, so it points at the label.
    spans = ((4, 3, 12), (5, 4, 11), (6, 5, 10), (7, 5, 10), (8, 6, 9), (9, 6, 9), (10, 7, 8), (11, 7, 8))
    for x, y0, y1 in spans:
        for y in range(y0, y1 + 1):
            img.set(x, y, WHITE)
    solid = set()
    for y in range(16):
        for x in range(16):
            if img.get(x, y)[3] != 0:
                solid.add((x, y))
    ring = set()
    for x, y in solid:
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < 16 and 0 <= ny < 16 and (nx, ny) not in solid:
                ring.add((nx, ny))
    for x, y in ring:
        img.set(x, y, DARK)
    return img


def _icon_spark():
    """Four-point flow spark (pure white, tinted at runtime)."""
    img = _Image(16, 16)
    for y in range(16):
        for x in range(16):
            d = abs(x - 7.5) + abs(y - 7.5)
            if d <= 3.5 or (abs(x - 7.5) <= 0.6 and abs(y - 7.5) <= 7.0) or (abs(y - 7.5) <= 0.6 and abs(x - 7.5) <= 7.0):
                img.set(x, y, WHITE)
    for y in range(16):
        for x in range(16):
            if img.get(x, y)[3] != 0:
                continue
            near = any(0 <= x + dx < 16 and 0 <= y + dy < 16 and img.get(x + dx, y + dy)[3] != 0
                       for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            if near:
                img.set(x, y, DARK)
    return img



def _burst():
    """Twelve-point pop burst (pure white with ink outline, tinted at runtime)."""
    img = _Image(64, 64)
    for y in range(64):
        for x in range(64):
            dx, dy = x - 31.5, y - 31.5
            radius = math.hypot(dx, dy)
            ang = math.atan2(dy, dx) % math.tau
            seg = (ang / (math.tau / 12.0)) % 1.0
            valley = abs(seg - 0.5) * 2.0
            if radius <= 29.0 - 16.0 * (valley ** 1.6):
                img.set(x, y, WHITE)
    for y in range(64):
        for x in range(64):
            if img.get(x, y)[3] != 0:
                continue
            near = any(0 <= x + dx < 64 and 0 <= y + dy < 64 and img.get(x + dx, y + dy)[3] != 0
                       for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            if near:
                img.set(x, y, DARK)
    return img


def _checker_band():
    """Tileable 8x8 two-row checker strip with ink edge lines (tinted at runtime)."""
    img = _Image(8, 8)
    for y in range(8):
        for x in range(8):
            if y == 0 or y == 7:
                img.set(x, y, DARK)
            elif (x < 4) != (y < 4):
                img.set(x, y, WHITE)
    return img

def _save_all(root, folder, files):
    out = os.path.join(root, folder)
    os.makedirs(out, exist_ok=True)
    for name, image in files.items():
        image.save(os.path.join(out, name))
    return len(files)


def write_all(root):
    count = 0
    count += _save_all(root, OUT_DIR, {
        "panel.png": _panel(),
        "card.png": _card(),
        "plate.png": _plate(),
        "ribbon.png": _ribbon(),
        "bubble.png": _bubble(),
        "bubble_tail.png": _bubble_tail(),
        "burst.png": _burst(),
        "checker_band.png": _checker_band(),
    })
    count += _save_all(root, BUTTON_DIR, {
        "button_normal.png": _button(rgba(58, 66, 116, 255), rgba(124, 138, 198, 255), accent=rgba(190, 204, 250, 255)),
        "button_hover.png": _button(rgba(80, 92, 156, 255), rgba(255, 207, 74, 255), hover=True, accent=rgba(255, 244, 186, 255)),
        "button_pressed.png": _button(rgba(36, 41, 78, 255), rgba(238, 188, 62, 255), press=True),
        "button_gold_normal.png": _button(rgba(250, 186, 58, 255), rgba(255, 240, 186, 255)),
        "button_gold_hover.png": _button(rgba(255, 212, 88, 255), rgba(255, 255, 255, 255), hover=True, accent=rgba(255, 255, 255, 255)),
        "button_gold_pressed.png": _button(rgba(206, 146, 40, 255), rgba(255, 226, 150, 255), press=True),
    })
    count += _save_all(root, ICON_DIR, {
        "keycap.png": _keycap(),
        "check_on.png": _check_box(True),
        "check_off.png": _check_box(False),
        "spin_updown.png": _spin_arrows(),
        "icon_arrow.png": _icon_arrow(),
        "icon_spark.png": _icon_spark(),
    })
    return count
