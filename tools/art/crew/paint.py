"""Shared paint helpers for the Give & Go crew avatars.

Crew sheets are full-colour pixel art. Team-colour cloth is painted in pure
neutral greys (T_LITE..T_DEEP); the game tints only neutral pixels
(saturation below 0.05, brightness above 0.24) with the player colour, so ink
and every avatar's own colours stay exactly as painted.
"""
import math

from raster import Image, gray, mix, shade, rgba, lighten, darken, with_alpha

FRAME = 44
FEET_Y = 36
INK = gray(32)

T_LITE = gray(250)
T_MID = gray(214)
T_SHADE = gray(170)
T_DEEP = gray(116)
T_DARK = gray(78)

EARTH = (56, 40, 62, 255)
CREAM = rgba(250, 242, 224)
GOLD = rgba(255, 204, 64)
WOOD = rgba(164, 108, 62)
WOOD_DARK = rgba(110, 70, 42)
STEEL = rgba(170, 196, 220)
STEEL_DARK = rgba(96, 118, 148)
STEEL_LITE = rgba(222, 236, 246)
PURPLE = rgba(128, 88, 200)
PURPLE_DARK = rgba(76, 50, 138)
PURPLE_LITE = rgba(176, 140, 236)
GINGER = rgba(232, 128, 58)
RED = rgba(226, 84, 88)
RED_DARK = rgba(158, 50, 62)
GREEN = rgba(106, 192, 102)
GREEN_DARK = rgba(58, 128, 78)
GREEN_LITE = rgba(170, 228, 132)
ORANGE = rgba(248, 158, 68)
ORANGE_DARK = rgba(198, 102, 50)
PEACH = rgba(250, 206, 166)
PINK = rgba(248, 188, 194)
INDIGO = rgba(78, 76, 136)
INDIGO_DARK = rgba(50, 46, 92)
TEAL = rgba(88, 202, 202)
TEAL_DARK = rgba(46, 132, 148)
IVORY = rgba(248, 236, 210)
KHAKI = rgba(202, 172, 108)
KHAKI_DARK = rgba(150, 122, 72)
ROSE = rgba(244, 142, 160)
CYAN = rgba(140, 236, 250)


def lit(col, amount=0.34):
    """Lighter shade that keeps saturation (never clips to neutral)."""
    return mix(col, (255, 244, 224, 255), amount)


def dim(col, amount=0.3):
    """Darker shade toward a warm plum (keeps saturation, never neutral)."""
    return mix(col, EARTH, amount)


class Geo:
    """Per-frame skeleton positions derived from a pose dict."""

    def __init__(self, pose):
        self.cx = 22.0 + pose.get("cx", 0.0)
        self.dy = pose.get("dy", 0)
        self.lean = pose.get("lean", 0.0)
        self.hip_y = 29 + self.dy
        self.top = 15 + self.dy
        self.bottom = 30 + self.dy
        self.sh_y = self.top + 5
        self.head_x = self.cx + self.lean * 1.1
        self.head_y = 16 + self.dy
        self.sway = pose.get("sway", 0)


def limb(img, x0, y0, x1, y1, width, col, tip_col=None):
    steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * 1.4))
    for i in range(steps + 1):
        t = i / steps
        img.fill_rect(round(x0 + (x1 - x0) * t - width / 2.0), round(y0 + (y1 - y0) * t - width / 2.0), width, width, col)
    if tip_col is not None:
        img.circle(round(x1), round(y1), width / 2.0, tip_col)


def arm(img, g, pose, front, col, hand):
    if front:
        dx, dy = pose.get("arm_front", (6, 4))
        sx = g.cx + g.lean * 0.5 + 6
    else:
        dx, dy = pose.get("arm_back", (-6, 4))
        sx = g.cx + g.lean * 0.5 - 7
    limb(img, sx, g.sh_y, sx + dx, g.sh_y + dy, 4, col, hand)
    return sx + dx, g.sh_y + dy


def hand_pos(g, pose, front=True):
    dx, dy = pose.get("arm_front" if front else "arm_back", (6, 4) if front else (-6, 4))
    sx = g.cx + g.lean * 0.5 + (6 if front else -7)
    return sx + dx, g.sh_y + dy


def leg(img, hip_x, hip_y, delta, trouser, boot):
    foot_x = hip_x + delta[0]
    foot_y = FEET_Y - delta[1]
    limb(img, hip_x, hip_y - 1, foot_x, foot_y - 4, 5, trouser)
    bx = int(round(foot_x - 3))
    by = int(round(foot_y - 4))
    img.fill_rect(bx, by, 8, 5, boot)
    img.fill_rect(bx, by, 8, 1, trouser)
    img.fill_rect(bx, by + 4, 8, 1, dim(boot, 0.42))


def legs(img, g, pose, boot, trouser=None, front_trouser=None):
    trouser = trouser or T_SHADE
    front_trouser = front_trouser or T_MID
    lx = g.cx + g.lean * 0.5
    leg(img, lx - 4, g.hip_y, pose.get("leg_back", (-3, 0)), trouser, boot)
    leg(img, lx + 4, g.hip_y, pose.get("leg_front", (3, 0)), front_trouser, boot)


def torso(img, g, cols=None, belt=None, cx_shift=0.0):
    lite, mid, sh_d, deep = cols if cols else (T_LITE, T_MID, T_SHADE, T_DEEP)
    cx = g.cx + g.lean * 0.4 + cx_shift
    top, bottom = g.top, g.bottom
    for y in range(top, bottom + 1):
        t = (y - top) / float(max(1, bottom - top))
        half = int(round(10.0 + 1.8 * math.sin(min(1.0, t * 1.35) * math.pi * 0.5)))
        x0 = int(round(cx + g.lean * (1.0 - t) * 0.8)) - half
        for x in range(x0, x0 + half * 2 + 1):
            col = mid
            if y <= top + 2 and x <= x0 + half:
                col = lite
            elif x <= x0 + 1:
                col = lite
            elif x >= x0 + half * 2 - 1 or y >= bottom - 1:
                col = deep
            elif x >= x0 + half + 1:
                col = sh_d
            img.set(x, y, col)
    if belt is not None:
        img.hline(int(round(cx - 8)), top + 10, 17, belt)


def head(img, hx, hy, skin, r=8.8, light=None, dark=None):
    light = light or lit(skin, 0.3)
    dark = dark or dim(skin, 0.26)
    img.circle(hx, hy, r, skin)
    img.circle(hx - 2.0, hy - 2.2, r * 0.74, light)
    img.circle(hx + 2.2, hy + 2.0, r * 0.72, dark)
    img.ellipse(hx + 0.8, hy - 0.4, r * 0.64, r * 0.68, skin)


def face(img, g, pose, glint=None, ox=0.0, oy=0.0, mouth=True):
    hx = int(round(g.head_x + ox))
    hy = int(round(g.head_y + oy))
    mode = pose.get("eyes", "normal")
    ex0, ex1 = hx - 1, hx + 4
    if mode == "x":
        for ex in (ex0, ex1):
            img.set(ex, hy - 2, INK)
            img.set(ex + 1, hy - 1, INK)
            img.set(ex + 1, hy - 2, INK)
            img.set(ex, hy - 1, INK)
    elif mode == "happy":
        for ex in (ex0, ex1):
            img.set(ex, hy - 1, INK)
            img.set(ex + 1, hy - 2, INK)
            img.set(ex + 2, hy - 1, INK)
    elif mode == "sad":
        # Downcast: a closed lid sloping down toward the outside of the face.
        for ex in (ex0, ex1):
            img.fill_rect(ex, hy - 2, 3, 1, INK)
            img.set(ex + 2, hy - 1, INK)
    else:
        for ex in (ex0, ex1):
            img.fill_rect(ex, hy - 3, 2, 3, INK)
            img.set(ex, hy - 3, glint or (255, 248, 230, 255))
    if mouth:
        img.fill_rect(hx + 1, hy + 2, 2, 1, INK)


def blush(img, g, color=ROSE, oy=1, ox=0.0):
    hx = int(round(g.head_x + ox))
    hy = int(round(g.head_y + oy))
    img.fill_rect(hx - 6, hy + 1, 2, 1, color)
    img.fill_rect(hx + 8, hy + 1, 2, 1, color)


def point_in_poly(px, py, points):
    inside = False
    count = len(points)
    j = count - 1
    for i in range(count):
        xi, yi = points[i]
        xj, yj = points[j]
        if ((yi > py) != (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


def poly(img, points, col):
    for y in range(img.h):
        for x in range(img.w):
            if point_in_poly(x + 0.5, y + 0.5, points):
                img.set(x, y, col)


def streaks(img, g, pose):
    if not pose.get("streak"):
        return
    for sy, length in ((g.top + 1, 10), (g.top + 8, 13), (g.top + 16, 9)):
        img.hline(2, sy, length, with_alpha(rgba(255, 236, 160), 140))


def collar(img, g, col, width=12):
    """Small neck scarf / collar band right below the head."""
    img.fill_rect(int(round(g.cx - width * 0.5 - 1)), g.top - 1, width, 4, col)
    img.fill_rect(int(round(g.cx - width * 0.5 - 1)), g.top - 1, width, 1, lit(col, 0.3))


def star(img, x, y, col, size=2):
    img.set(int(x), int(y), col)
    for d in range(1, size + 1):
        img.set(int(x) - d, int(y), col)
        img.set(int(x) + d, int(y), col)
        img.set(int(x), int(y) - d, col)
        img.set(int(x), int(y) + d, col)


def finish(img):
    from raster import outline
    outline(img, INK)
    return img


def blank():
    return Image(FRAME, FRAME)
