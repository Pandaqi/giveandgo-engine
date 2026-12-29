"""Pixel-art player sheets: classic 22 x 34 body and compact square body.

Tinted sprites are drawn in neutral white/gray values; the game multiplies
them with colours from data resources (PlayerTune).
"""
import math
import random

from raster import Image, outline, gray, rgba, with_alpha, mix, shade, speckle

OUT = gray(36)
INK = gray(50)
LITE = gray(250)
MID = gray(214)
SHADE = gray(170)
DEEP = gray(124)
FACE = gray(236)
WHITE = gray(255)

ARCHER_FRAME = 48
FEET_Y = 41


def _limb(img, x0, y0, x1, y1, width, col, tip_col=None):
    steps = max(2, int(math.hypot(x1 - x0, y1 - y0)))
    for i in range(steps + 1):
        t = i / steps
        _shadow_rect(img, round(x0 + (x1 - x0) * t - width / 2), round(y0 + (y1 - y0) * t - width / 2), width, width, col)
    if tip_col is not None:
        img.circle(x1, y1, width / 2.0 + 0.5, tip_col)


def _shadow_rect(img, x, y, w, h, col):
    img.fill_rect(x, y, w, h, col)


def _leg(img, hip_x, hip_y, delta, col, boot):
    foot_x = hip_x + delta[0]
    foot_y = FEET_Y - delta[1]
    _limb(img, hip_x, hip_y, foot_x, foot_y - 3, 5, col)
    img.fill_rect(int(round(foot_x - 3)), int(round(foot_y - 3)), 7, 4, boot)
    img.fill_rect(int(round(foot_x - 3)), int(round(foot_y - 3)), 7, 1, col)
    img.set(int(round(foot_x - 4)), int(round(foot_y - 1)), boot)


def _torso(img, hip_x, lean, sh_y, hip_y):
    rows = hip_y + 2 - sh_y
    for i in range(rows):
        t = i / float(max(1, rows - 1))
        half = int(round(5.0 + t * 2.6))
        cx = int(round(hip_x + lean * (1.0 - t) * 1.2))
        for x in range(cx - half, cx + half + 1):
            col = LITE
            if x >= cx + half - 1:
                col = DEEP
            elif x > cx + half * 0.45:
                col = SHADE
            elif x > cx + half * 0.1:
                col = MID
            img.set(x, sh_y + i, col)
    by = hip_y - 3
    img.hline(int(round(hip_x - 7)), by, 14, INK)
    img.fill_rect(int(round(hip_x - 2)), by - 1, 4, 3, FACE)
    img.set(int(round(hip_x - 1)), by, DEEP)


def _head(img, hx, hy, eyes):
    hx = int(round(hx))
    hy = int(round(hy))
    img.circle(hx, hy, 8.3, LITE)
    img.circle(hx + 2.6, hy + 2.0, 6.2, SHADE)
    img.circle(hx, hy, 7.4, LITE)
    img.line(hx - 3, hy - 8, hx - 6, hy - 12, DEEP)
    img.fill_rect(hx - 8, hy - 14, 3, 2, MID)
    img.ellipse(hx + 2.4, hy + 1.2, 4.3, 4.7, FACE)
    img.fill_rect(hx + 1, hy - 4, 6, 2, DEEP)
    e = INK
    if eyes == "x":
        for ex in (hx + 1, hx + 5):
            img.set(ex, hy, e)
            img.set(ex + 1, hy + 1, e)
            img.set(ex + 1, hy, e)
            img.set(ex, hy + 1, e)
    elif eyes == "happy":
        img.fill_rect(hx + 1, hy, 1, 1, e)
        img.fill_rect(hx + 2, hy + 1, 1, 1, e)
        img.fill_rect(hx + 5, hy, 1, 1, e)
        img.fill_rect(hx + 4, hy + 1, 1, 1, e)
    else:
        img.fill_rect(hx + 1, hy, 2, 3, e)
        img.fill_rect(hx + 5, hy, 1, 3, e)
        img.set(hx + 1, hy, FACE)


def _helm_knight(img, hx, hy):
    hx = int(round(hx))
    hy = int(round(hy))
    img.circle(hx, hy - 1, 8.6, LITE)
    img.circle(hx + 2.4, hy, 6.2, SHADE)
    img.fill_rect(hx - 7, hy - 2, 15, 2, INK)
    img.fill_rect(hx + 1, hy - 1, 3, 1, WHITE)
    img.fill_rect(hx + 5, hy - 1, 2, 1, WHITE)
    img.fill_rect(hx - 1, hy - 10, 3, 6, MID)
    img.fill_rect(hx - 3, hy - 11, 7, 2, LITE)


def _hat_mage(img, hx, hy):
    hx = int(round(hx))
    hy = int(round(hy))
    img.fill_rect(hx - 11, hy - 5, 23, 3, MID)
    img.fill_rect(hx - 12, hy - 5, 3, 2, SHADE)
    for i in range(8):
        half = max(1, (8 - i) // 3 + 1)
        img.fill_rect(hx - half + 1 + i // 3, hy - 6 - i, half * 2, 1, LITE if i > 2 else MID)
    img.fill_rect(hx + 3, hy - 15, 2, 2, WHITE)


def _hood_rogue(img, hx, hy):
    hx = int(round(hx))
    hy = int(round(hy))
    img.circle(hx, hy - 1, 9.0, MID)
    img.circle(hx + 2.4, hy, 6.4, SHADE)
    img.fill_rect(hx - 5, hy - 2, 12, 6, FACE)
    img.fill_rect(hx - 1, hy, 2, 3, INK)
    img.fill_rect(hx + 4, hy, 1, 3, INK)
    img.fill_rect(hx - 9, hy + 5, 19, 3, DEEP)
    img.fill_rect(hx - 10, hy + 8, 4, 5, DEEP)


_ACCESSORIES = (None, _helm_knight, _hat_mage, _hood_rogue)


def _archer(pose, character=0):
    img = Image(ARCHER_FRAME, ARCHER_FRAME)
    dy = pose.get("dy", 0)
    lean = pose.get("lean", 0.0)
    hip_x = 24.0 + pose.get("hip", 0.0)
    hip_y = 31 + dy
    sh_y = hip_y - 12
    back = pose.get("arm_back", (-5, 7))
    front = pose.get("arm_front", (6, 7))
    _limb(img, hip_x + lean * 0.5 - 6, sh_y + 3, hip_x + lean * 0.5 - 6 + back[0], sh_y + 3 + back[1], 4, SHADE, DEEP)
    _leg(img, hip_x - 4, hip_y, pose.get("leg_back", (-3, 0)), SHADE, DEEP)
    _leg(img, hip_x + 4, hip_y, pose.get("leg_front", (3, 0)), MID, SHADE)
    _torso(img, hip_x, lean, sh_y, hip_y)
    head_x = hip_x + lean * 1.5
    head_y = sh_y - 5 + (1 if character == 3 else 0)
    if character == 2:
        _head(img, head_x, head_y + 1, pose.get("eyes", "normal"))
    else:
        _head(img, head_x, head_y, pose.get("eyes", "normal"))
    accessory = _ACCESSORIES[character % len(_ACCESSORIES)]
    if accessory is not None:
        accessory(img, head_x, head_y)
    fx = front
    _limb(img, hip_x + lean * 0.5 + 5, sh_y + 3, hip_x + lean * 0.5 + 5 + fx[0], sh_y + 3 + fx[1], 4, LITE, MID)
    if pose.get("streak"):
        for sy, length in ((15, 9), (23, 12), (31, 8)):
            img.hline(2, sy, length, with_alpha(WHITE, 110))
    outline(img, OUT)
    return img


def make_players():
    """Classic player sheet (22 x 34 body): 12 animation frames per row, one
    row per character (0 Scout, 1 Knight helmet, 2 Mage hat, 3 Rogue hood)."""
    poses = [
        {"leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (6, 7), "arm_back": (-5, 7)},  # IDLE
        {"dy": -1, "lean": 1.5, "leg_front": (8, 4), "leg_back": (-7, 1), "arm_front": (-5, 5), "arm_back": (7, 2)},  # RUN_0
        {"dy": 0, "lean": 1.0, "leg_front": (3, 2), "leg_back": (-3, 0), "arm_front": (4, 6), "arm_back": (-3, 5)},  # RUN_1
        {"dy": -1, "lean": 1.5, "leg_front": (8, 4), "leg_back": (-7, 1), "arm_front": (6, 2), "arm_back": (-5, 5)},  # RUN_2
        {"dy": 0, "lean": 1.0, "leg_front": (-2, 0), "leg_back": (3, 2), "arm_front": (-3, 5), "arm_back": (4, 6)},  # RUN_3
        {"dy": -1, "lean": 1.0, "leg_front": (4, 4), "leg_back": (-4, 3), "arm_front": (5, -4), "arm_back": (-5, -3)},  # JUMP
        {"dy": 1, "lean": 0.0, "leg_front": (4, 0), "leg_back": (-4, 0), "arm_front": (8, -1), "arm_back": (-8, 0)},  # FALL
        {"dy": 0, "lean": 2.0, "leg_front": (12, 5), "leg_back": (-5, 0), "arm_front": (9, -2), "arm_back": (-6, 4)},  # KICK
        {"dy": 0, "lean": 0.5, "leg_front": (4, 0), "leg_back": (-4, 0), "arm_front": (4, -9), "arm_back": (-2, -10)},  # HOLD
        {"dy": -1, "lean": 0.0, "leg_front": (4, 0), "leg_back": (-4, 0), "arm_front": (5, -11), "arm_back": (-6, -11), "eyes": "happy"},  # CHEER
        {"dy": -2, "lean": 3.0, "leg_front": (6, 0), "leg_back": (-9, 3), "arm_front": (9, 0), "arm_back": (-8, 1), "streak": True},  # DASH
        {"dy": 1, "lean": -1.0, "leg_front": (6, 0), "leg_back": (-6, 1), "arm_front": (4, -9), "arm_back": (-6, -8), "eyes": "x"},  # HURT
    ]
    characters = 4
    out = Image(ARCHER_FRAME * len(poses), ARCHER_FRAME * characters)
    for row in range(characters):
        for index, pose in enumerate(poses):
            out.blit(_archer(pose, row), index * ARCHER_FRAME, row * ARCHER_FRAME, blend=False)
    return out


COMPACT_FRAME = 44
COMPACT_FEET_Y = 36


def _c_limb(img, x0, y0, x1, y1, width, col, tip_col=None):
    steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * 1.4))
    for i in range(steps + 1):
        t = i / steps
        img.fill_rect(round(x0 + (x1 - x0) * t - width / 2.0), round(y0 + (y1 - y0) * t - width / 2.0), width, width, col)
    if tip_col is not None:
        img.circle(round(x1), round(y1), width / 2.0, tip_col)


def _c_leg(img, hip_x, hip_y, delta, col, boot):
    foot_x = hip_x + delta[0]
    foot_y = COMPACT_FEET_Y - delta[1]
    _c_limb(img, hip_x, hip_y - 1, foot_x, foot_y - 4, 5, col)
    img.fill_rect(int(round(foot_x - 3)), int(round(foot_y - 4)), 8, 5, boot)
    img.fill_rect(int(round(foot_x - 3)), int(round(foot_y - 4)), 8, 1, col)


def _c_torso(img, cx, lean, top, bottom):
    """Chunky rounded one-tile torso: bright top-left, deep bottom-right rim."""
    for y in range(top, bottom + 1):
        t = (y - top) / float(max(1, bottom - top))
        half = int(round(10.5 + 1.8 * math.sin(min(1.0, t * 1.35) * math.pi * 0.5)))
        x0 = int(round(cx + lean * (1.0 - t) * 0.8)) - half
        for x in range(x0, x0 + half * 2 + 1):
            col = MID
            if y <= top + 2 and x <= x0 + half:
                col = LITE
            elif x <= x0 + 1:
                col = LITE
            elif x >= x0 + half * 2 - 1 or y >= bottom - 1:
                col = DEEP
            elif x >= x0 + half + 1:
                col = SHADE
            img.set(x, y, col)
    # belt and buckle
    img.hline(int(round(cx - 8)), top + 10, 18, INK)
    img.fill_rect(int(round(cx - 1)), top + 9, 4, 3, LITE)
    img.set(int(round(cx)), top + 10, DEEP)


def _c_head(img, hx, hy, eyes):
    hx = int(round(hx))
    hy = int(round(hy))
    img.circle(hx, hy, 9.0, MID)
    img.circle(hx - 2.2, hy - 2.0, 6.6, LITE)
    img.circle(hx + 2.4, hy + 2.0, 6.4, SHADE)
    img.ellipse(hx + 2.6, hy + 1.0, 5.4, 5.0, FACE)
    e = INK
    ex = hx + 2
    if eyes == "x":
        for ox in (ex - 3, ex + 2):
            img.set(ox, hy - 1, e)
            img.set(ox + 1, hy, e)
            img.set(ox + 1, hy - 1, e)
            img.set(ox, hy, e)
    elif eyes == "happy":
        for ox in (ex - 3, ex + 2):
            img.set(ox, hy, e)
            img.set(ox + 1, hy - 1, e)
            img.set(ox + 2, hy, e)
    else:
        img.fill_rect(ex - 3, hy - 2, 2, 4, e)
        img.fill_rect(ex + 2, hy - 2, 2, 4, e)
        img.set(ex - 3, hy - 2, FACE)
        img.set(ex + 2, hy - 2, FACE)
        img.fill_rect(ex, hy + 3, 2, 1, e)


def _c_cap_scout(img, hx, hy):
    """Scout: padded cap with a forward brim and a trailing scarf tail."""
    hx = int(round(hx))
    hy = int(round(hy))
    img.ellipse(hx - 1, hy - 5, 9.2, 5.6, MID)
    img.ellipse(hx - 2.5, hy - 6.4, 5.4, 2.8, LITE)
    img.fill_rect(hx - 9, hy - 3, 18, 2, DEEP)
    img.fill_rect(hx + 3, hy - 4, 9, 3, MID)
    img.fill_rect(hx + 4, hy - 2, 8, 1, DEEP)
    img.fill_rect(hx - 13, hy - 3, 5, 3, DEEP)
    img.set(hx - 14, hy - 2, MID)


def _c_helm_knight(img, hx, hy):
    """Knight: full visor helm with a tall bright crest."""
    hx = int(round(hx))
    hy = int(round(hy))
    img.circle(hx, hy - 1, 9.4, LITE)
    img.circle(hx + 2.6, hy + 1.4, 7.2, MID)
    img.fill_rect(hx - 3, hy, 12, 3, INK)
    img.fill_rect(hx + 2, hy + 1, 2, 1, WHITE)
    img.fill_rect(hx + 6, hy + 1, 1, 1, WHITE)
    img.fill_rect(hx - 3, hy + 4, 11, 2, SHADE)
    img.fill_rect(hx - 1, hy - 13, 4, 5, DEEP)
    img.fill_rect(hx - 4, hy - 14, 9, 3, LITE)


def _c_hat_mage(img, hx, hy):
    """Mage: wide-brimmed pointed hat that bends forward."""
    hx = int(round(hx))
    hy = int(round(hy))
    img.fill_rect(hx - 11, hy - 5, 22, 3, DEEP)
    img.fill_rect(hx - 9, hy - 6, 17, 1, MID)
    for i in range(9):
        half = max(1, 6 - i // 2)
        x0 = hx + i // 3 - half
        img.fill_rect(x0, hy - 7 - i, half * 2, 1, LITE if i < 3 else MID)
        img.set(x0 + half * 2 - 1, hy - 7 - i, SHADE)
    img.fill_rect(hx + 2, hy - 15, 2, 2, LITE)
    img.set(hx + 1, hy - 9, WHITE)


def _c_hood_rogue(img, hx, hy):
    """Rogue: pointed hood with a shadowed face and a bright eye glint."""
    hx = int(round(hx))
    hy = int(round(hy))
    img.circle(hx - 1, hy - 1, 9.8, MID)
    img.circle(hx + 2.8, hy + 1.6, 7.4, SHADE)
    img.ellipse(hx + 2.4, hy + 1.2, 5.2, 5.6, DEEP)
    img.fill_rect(hx + 1, hy, 2, 2, LITE)
    img.fill_rect(hx + 5, hy, 1, 2, LITE)
    img.fill_rect(hx - 12, hy - 4, 4, 4, SHADE)
    img.fill_rect(hx - 10, hy - 8, 4, 5, MID)
    img.line(hx - 7, hy - 7, hx - 1, hy - 9, SHADE)


_COMPACT_ACCESSORIES = (None, _c_cap_scout, _c_helm_knight, _c_hat_mage, _c_hood_rogue)


def _compact_player(pose, character=0):
    """One compact (~1 tile square) character frame with a heavy silhouette."""
    img = Image(COMPACT_FRAME, COMPACT_FRAME)
    cx = 22.0 + pose.get("cx", 0.0)
    dy = pose.get("dy", 0)
    lean = pose.get("lean", 0.0)
    hip_y = 29 + dy
    top = 15 + dy
    bottom = 30 + dy
    back = pose.get("arm_back", (-5, 4))
    front = pose.get("arm_front", (5, 4))
    sh_y = top + 5
    _c_limb(img, cx + lean * 0.5 - 7, sh_y, cx + lean * 0.5 - 7 + back[0], sh_y + back[1], 4, SHADE, DEEP)
    _c_leg(img, cx + lean * 0.5 - 4, hip_y, pose.get("leg_back", (-3, 0)), SHADE, DEEP)
    _c_leg(img, cx + lean * 0.5 + 4, hip_y, pose.get("leg_front", (3, 0)), MID, SHADE)
    _c_torso(img, cx + lean * 0.4, lean, top, bottom)
    head_x = cx + lean * 1.1
    head_y = 16 + dy
    _c_head(img, head_x, head_y, pose.get("eyes", "normal"))
    accessory = _COMPACT_ACCESSORIES[character % len(_COMPACT_ACCESSORIES)]
    if accessory is not None:
        accessory(img, head_x, head_y)
    _c_limb(img, cx + lean * 0.5 + 6, sh_y, cx + lean * 0.5 + 6 + front[0], sh_y + front[1], 4, LITE, MID)
    if pose.get("streak"):
        for sy, length in ((17, 10), (25, 13), (33, 9)):
            img.hline(2, sy, length, with_alpha(WHITE, 80))
    outline(img, OUT)
    return img


def make_players_compact():
    """Compact player sheet (28 x 28 body, ~1 tile square): 12 animation frames
    per row, one row per character (0 Scout, 1 Knight, 2 Mage, 3 Rogue)."""
    poses = [
        {"leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (6, 4), "arm_back": (-6, 4)},  # IDLE
        {"dy": -1, "lean": 1.0, "leg_front": (6, 3), "leg_back": (-6, 1), "arm_front": (-4, 4), "arm_back": (5, 2)},  # RUN_0
        {"dy": 0, "lean": 0.5, "leg_front": (2, 2), "leg_back": (-2, 0), "arm_front": (4, 4), "arm_back": (-4, 4)},  # RUN_1
        {"dy": -1, "lean": 1.0, "leg_front": (6, 3), "leg_back": (-6, 1), "arm_front": (5, 1), "arm_back": (-4, 4)},  # RUN_2
        {"dy": 0, "lean": 0.5, "leg_front": (-1, 0), "leg_back": (3, 2), "arm_front": (-4, 4), "arm_back": (4, 4)},  # RUN_3
        {"dy": -1, "lean": 0.5, "leg_front": (3, 3), "leg_back": (-4, 2), "arm_front": (5, -5), "arm_back": (-6, -4)},  # JUMP
        {"dy": 1, "lean": 0.0, "leg_front": (4, 0), "leg_back": (-4, 0), "arm_front": (7, -2), "arm_back": (-7, -1)},  # FALL
        {"dy": 0, "lean": 1.5, "leg_front": (8, 5), "leg_back": (-5, 0), "arm_front": (7, -2), "arm_back": (-7, 3)},  # KICK
        {"dy": 0, "lean": 0.5, "leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (5, -11), "arm_back": (-5, -11)},  # HOLD
        {"dy": -1, "lean": 0.0, "leg_front": (3, 0), "leg_back": (-3, 0), "arm_front": (5, -12), "arm_back": (-6, -12), "eyes": "happy"},  # CHEER
        {"dy": -1, "lean": 2.5, "leg_front": (5, 0), "leg_back": (-8, 3), "arm_front": (8, 0), "arm_back": (-8, 1), "streak": True},  # DASH
        {"dy": 1, "lean": -1.5, "leg_front": (5, 0), "leg_back": (-5, 1), "arm_front": (5, -7), "arm_back": (-7, -3), "eyes": "x"},  # HURT
    ]
    characters = 4
    out = Image(COMPACT_FRAME * len(poses), COMPACT_FRAME * characters)
    for row in range(characters):
        for index, pose in enumerate(poses):
            out.blit(_compact_player(pose, row), index * COMPACT_FRAME, row * COMPACT_FRAME, blend=False)
    return out

