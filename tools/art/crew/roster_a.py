"""Crew roster A: Wizard, Explorer, Knight, Dragon, Ninja, Pirate."""
from .paint import (
    CREAM, CYAN, GOLD, GREEN, GREEN_DARK, GREEN_LITE, GINGER, INDIGO, INDIGO_DARK,
    INK, IVORY, KHAKI, KHAKI_DARK, ORANGE, ORANGE_DARK, PEACH, PINK, PURPLE, PURPLE_DARK,
    PURPLE_LITE, RED, RED_DARK, ROSE, STEEL, STEEL_DARK, STEEL_LITE, T_DARK,
    T_DEEP, T_LITE, T_MID, T_SHADE, WOOD, WOOD_DARK, CYAN,
    arm, blush, collar, dim, face, hand_pos, head, legs, limb, lit, poly,
    star, torso,
)


def wizard(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Cape trailing behind.
    poly(img, [(cx - 5, top), (cx - 14, bottom + 3), (cx - 9, bottom + 4), (cx - 2, top + 6)], T_DEEP)
    arm(img, g, pose, False, T_SHADE, T_DEEP)
    legs(img, g, pose, PURPLE_DARK)
    torso(img, g, belt=GOLD)
    # Robe skirt over the legs.
    poly(img, [(cx - 9, bottom - 3), (cx + 10, bottom - 3), (cx + 11, g.hip_y + 5), (cx - 10, g.hip_y + 5)], T_SHADE)
    img.hline(int(cx - 9), g.hip_y + 4, 20, T_DEEP)
    head(img, hx, hy, PEACH)
    face(img, g, pose, oy=1)
    # Long cream beard flowing down the front (below the mouth).
    poly(img, [(hx - 5, hy + 4), (hx + 8, hy + 4), (hx + 9, hy + 9), (hx + 5, hy + 12), (hx + 1, hy + 9), (hx - 3, hy + 7)], IVORY)
    img.fill_rect(int(hx + 4), int(hy + 6), 2, 5, dim(IVORY, 0.18))
    # Wide-brimmed bent purple hat, raised to show the eyes (fits the frame).
    img.fill_rect(int(hx - 12), int(hy - 7), 25, 3, PURPLE_DARK)
    img.fill_rect(int(hx - 11), int(hy - 8), 21, 1, PURPLE)
    for i in range(8):
        half = max(1, 7 - i)
        x0 = int(round(hx - half - i * 0.6))
        y = int(hy - 7 - i)
        img.fill_rect(x0, y, half * 2, 1, PURPLE)
        img.fill_rect(x0, y, max(1, half // 2), 1, PURPLE_LITE)
        img.set(x0 + half * 2 - 1, y, PURPLE_DARK)
    img.fill_rect(int(hx - 8), int(hy - 7), 16, 2, GOLD)
    star(img, hx - 6, hy - 12, GOLD, 2)
    # Staff with a glowing orb in the front hand (orb stays inside the frame).
    fx, fy = hand_pos(g, pose, True)
    sx = int(round(fx + 1))
    oy = max(fy - 13.0, 4.0)
    img.fill_rect(sx, int(oy + 1), 2, int(fy + 5 - oy), WOOD)
    img.fill_rect(sx, int(oy + 1), 1, int(fy + 5 - oy), lit(WOOD, 0.3))
    img.circle(sx + 0.5, oy, 3.2, CYAN)
    img.circle(sx + 0.5, oy, 2.0, (236, 252, 255, 255))
    img.set(sx - 2, int(oy - 1), lit(CYAN, 0.4))
    arm(img, g, pose, True, T_LITE, PEACH)


def explorer(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Backpack with a rolled map poking up behind the shoulder.
    img.fill_rect(int(cx - 14), int(top + 1), 9, 13, WOOD_DARK)
    img.fill_rect(int(cx - 13), int(top + 1), 7, 3, WOOD)
    img.fill_rect(int(cx - 12), int(top + 8), 6, 4, WOOD)
    img.fill_rect(int(cx - 13), int(top - 6), 5, 9, CREAM)
    img.fill_rect(int(cx - 13), int(top - 4), 5, 2, RED)
    img.fill_rect(int(cx - 13), int(top - 6), 2, 9, lit(CREAM, 0.4))
    # Team scarf tail streaming behind.
    sw = g.sway
    for i, (yy, ln) in enumerate(((top - 1, 12), (top + 2, 9))):
        y = yy + (sw if i == 0 else -sw * 0.5)
        img.fill_rect(int(cx - 8 - ln), int(y), ln, 3, T_MID if i == 0 else T_SHADE)
        img.fill_rect(int(cx - 8 - ln), int(y + 2), ln, 1, T_DEEP)
    arm(img, g, pose, False, T_SHADE, WOOD)
    legs(img, g, pose, WOOD_DARK, T_SHADE, T_MID)
    torso(img, g, belt=WOOD_DARK)
    # Diagonal satchel strap and bag.
    img.line(cx - 5, top + 2, cx + 8, top + 10, WOOD_DARK)
    img.fill_rect(int(cx + 6), int(top + 9), 6, 5, WOOD)
    img.fill_rect(int(cx + 6), int(top + 9), 6, 1, GOLD)
    collar(img, g, T_LITE, 13)
    head(img, hx, hy, KHAKI)
    # Otter/meerkat muzzle and ear.
    img.circle(hx - 7, hy - 2, 2.6, dim(KHAKI, 0.22))
    img.ellipse(hx + 5.2, hy + 1.8, 4.0, 3.2, CREAM)
    img.fill_rect(int(hx + 7), int(hy + 1), 2, 2, WOOD_DARK)
    face(img, g, pose, ox=-0.5, oy=1)
    # Khaki pith helmet with a front lamp, sitting above the eyes.
    img.ellipse(hx, hy - 6.5, 9.8, 5.8, KHAKI)
    img.ellipse(hx - 2.0, hy - 8.2, 6.0, 3.0, lit(KHAKI, 0.32))
    img.ellipse(hx + 2.4, hy - 5.0, 7.0, 4.2, dim(KHAKI, 0.16))
    img.ellipse(hx - 0.6, hy - 7.0, 8.2, 4.4, KHAKI)
    img.fill_rect(int(hx - 12), int(hy - 4), 25, 3, KHAKI_DARK)
    img.fill_rect(int(hx - 11), int(hy - 4), 22, 1, KHAKI)
    img.fill_rect(int(hx - 8), int(hy - 6), 17, 1, WOOD_DARK)
    img.circle(hx + 7.5, hy - 6.5, 2.4, GOLD)
    img.circle(hx + 7.5, hy - 6.5, 1.3, CREAM)
    arm(img, g, pose, True, T_LITE, WOOD)


def knight(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Round shield slung on the back.
    img.circle(cx - 10, top + 8, 7.4, STEEL_DARK)
    img.circle(cx - 10, top + 8, 6.0, INDIGO)
    img.circle(cx - 11, top + 7, 1.9, GOLD)
    img.set(int(cx - 12), int(top + 6), lit(GOLD, 0.4))
    arm(img, g, pose, False, T_SHADE, STEEL_DARK)
    legs(img, g, pose, STEEL_DARK)
    torso(img, g, belt=WOOD_DARK)
    # Steel breastplate and pauldron.
    img.ellipse(cx + 1, top + 4, 8.6, 4.6, STEEL)
    img.ellipse(cx - 1, top + 2.4, 5.6, 2.4, STEEL_LITE)
    img.fill_rect(int(cx - 7), int(top + 8), 16, 1, STEEL_DARK)
    img.circle(cx - 7.5, top + 6, 2.6, STEEL_LITE)
    # Bucket helm with visor slit and peeking eyes.
    img.circle(hx, hy - 1, 9.4, STEEL)
    img.circle(hx - 2.6, hy - 3.0, 6.4, STEEL_LITE)
    img.circle(hx + 2.8, hy + 1.6, 6.8, STEEL_DARK)
    img.ellipse(hx + 0.4, hy - 0.6, 8.0, 7.2, STEEL)
    img.fill_rect(int(hx - 7), int(hy - 1), 16, 4, INDIGO_DARK)
    mode = pose.get("eyes", "normal")
    if mode == "x":
        for ex in (int(hx - 2), int(hx + 4)):
            img.set(ex, hy, CREAM)
            img.set(ex + 1, hy + 1, CREAM)
            img.set(ex + 1, hy, CREAM)
            img.set(ex, hy + 1, CREAM)
    elif mode == "happy":
        for ex in (int(hx - 2), int(hx + 4)):
            img.set(ex, hy + 1, CYAN)
            img.set(ex + 1, hy, CYAN)
            img.set(ex + 2, hy + 1, CYAN)
    else:
        for ex in (int(hx - 2), int(hx + 4)):
            img.fill_rect(ex, hy, 2, 2, CYAN)
            img.set(ex, hy, (236, 252, 255, 255))
    img.fill_rect(int(hx - 7), int(hy + 4), 16, 1, STEEL_DARK)
    img.fill_rect(int(hx + 1), int(hy + 3), 1, 2, STEEL_DARK)
    img.fill_rect(int(hx + 5), int(hy + 3), 1, 2, STEEL_DARK)
    # Team-colour plume curling back over the helm.
    for i, (px_, py_, r) in enumerate(((hx - 1, hy - 8.8, 3.4), (hx - 4, hy - 10.2, 3.2), (hx - 7.5, hy - 10.8, 2.8), (hx - 10.5, hy - 9.8, 2.4), (hx - 12.5, hy - 7.8, 1.8))):
        img.circle(px_, py_, r, T_MID if i % 2 else T_LITE)
    img.circle(hx - 2, hy - 9.2, 2.0, T_LITE)
    img.fill_rect(int(hx - 3), int(hy - 8), 6, 2, GOLD)
    arm(img, g, pose, True, T_LITE, STEEL_DARK)


def dragon(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Tail curling out behind, with an orange spade tip.
    tail = [(cx - 6, bottom - 3), (cx - 10, bottom - 2), (cx - 13.5, bottom - 5), (cx - 15.5, bottom - 8)]
    for i in range(3):
        x0, y0 = tail[i]
        x1, y1 = tail[i + 1]
        limb(img, x0, y0, x1, y1, 5 - i, GREEN_DARK)
    poly(img, [(cx - 18.5, bottom - 12), (cx - 12.5, bottom - 11), (cx - 15.5, bottom - 6.5)], ORANGE)
    # Team-colour wing on the back (two scalloped points).
    poly(img, [(cx - 4, top + 1), (cx - 14, top - 7), (cx - 15, top + 1), (cx - 18, top + 4), (cx - 9, top + 7)], T_MID)
    poly(img, [(cx - 5, top + 1), (cx - 14, top - 7), (cx - 12, top + 1)], T_LITE)
    img.line(cx - 6, top + 2, cx - 13, top + 3, T_DEEP)
    img.line(cx - 7, top + 4, cx - 12, top + 5, T_DEEP)
    arm(img, g, pose, False, GREEN_DARK, GREEN)
    legs(img, g, pose, ORANGE_DARK, GREEN_DARK, GREEN)
    torso(img, g, cols=(GREEN_LITE, GREEN, GREEN_DARK, dim(GREEN_DARK, 0.3)), belt=None)
    # Team-colour belly plates.
    img.ellipse(cx + 2.5, top + 8.5, 5.4, 6.6, T_MID)
    img.ellipse(cx + 1.5, top + 7.5, 3.6, 5.0, T_LITE)
    for yy in range(int(top + 6), int(top + 13), 3):
        img.hline(int(cx - 1), yy, 7, T_SHADE)
    head(img, hx, hy, GREEN)
    # Snout and fang.
    img.ellipse(hx + 7.0, hy + 1.6, 5.0, 3.8, GREEN)
    img.ellipse(hx + 7.2, hy + 0.4, 3.6, 2.0, GREEN_LITE)
    img.fill_rect(int(hx + 9), int(hy), 2, 1, INK)
    img.fill_rect(int(hx + 5), int(hy + 4), 2, 2, CREAM)
    face(img, g, pose, ox=-1.5, oy=-1)
    # Orange horns and neck spines.
    for ox, oy in ((-5, -8), (-1, -9)):
        poly(img, [(hx + ox - 2, hy + oy + 2), (hx + ox + 2, hy + oy + 1), (hx + ox - 1, hy + oy - 3)], ORANGE)
    poly(img, [(hx - 9, hy + 1), (hx - 7, hy - 3), (hx - 5, hy + 2)], ORANGE_DARK)
    arm(img, g, pose, True, GREEN, GREEN_LITE)


def ninja(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Katana hilt over the back shoulder (wood grip, gold guard, steel collar).
    img.line(cx - 12, top - 4, cx - 5, top + 2, WOOD_DARK)
    img.fill_rect(int(cx - 14), int(top - 6), 3, 3, GOLD)
    img.line(cx - 11, top - 2, cx - 6, top + 1, STEEL)
    # Two team-colour scarf tails streaming behind.
    sw = g.sway
    for i, (yy, ln) in enumerate(((hy, 13), (hy + 4, 10))):
        y = yy + sw * (1 if i == 0 else -0.6)
        img.fill_rect(int(cx - 7 - ln), int(y), ln, 3, T_MID if i == 0 else T_SHADE)
        img.fill_rect(int(cx - 7 - ln), int(y + 2), ln, 1, T_DEEP)
        img.fill_rect(int(cx - 7 - ln), int(y), 2, 2, T_LITE)
    arm(img, g, pose, False, T_SHADE, INDIGO_DARK)
    legs(img, g, pose, INDIGO_DARK)
    torso(img, g, belt=INDIGO_DARK)
    # Crossed gi collar.
    img.line(cx - 5, top + 1, cx + 7, top + 8, T_DEEP)
    img.line(cx + 3, top + 1, cx, top + 7, T_LITE)
    # Hooded cat head (compact, so the team-colour gi shows below it).
    hx_s, hy_s = hx, hy - 1
    img.circle(hx_s, hy_s, 8.6, INDIGO)
    img.circle(hx_s - 2.2, hy_s - 2.0, 6.0, lit(INDIGO, 0.3))
    img.circle(hx_s + 2.4, hy_s + 2.0, 6.2, INDIGO_DARK)
    img.circle(hx_s, hy_s - 0.5, 7.6, INDIGO)
    for ox in (-6, 1):
        poly(img, [(hx_s + ox - 2, hy_s - 5), (hx_s + ox + 2, hy_s - 6), (hx_s + ox, hy_s - 12)], INDIGO)
        poly(img, [(hx_s + ox - 1, hy_s - 6), (hx_s + ox + 1, hy_s - 7), (hx_s + ox, hy_s - 10)], ROSE)
    # Dark mask first, then the peach eye slit with big clear eyes.
    img.ellipse(hx_s + 1.0, hy_s + 3.6, 6.4, 3.8, INDIGO_DARK)
    img.ellipse(hx_s + 1.4, hy_s - 1.0, 6.6, 3.8, PEACH)
    mode = pose.get("eyes", "normal")
    ex0, ex1 = int(hx_s - 1), int(hx_s + 4)
    if mode == "happy":
        for ex in (ex0, ex1):
            img.set(ex, hy_s - 1, INK)
            img.set(ex + 1, hy_s - 2, INK)
            img.set(ex + 2, hy_s - 1, INK)
    elif mode == "x":
        for ex in (ex0, ex1):
            img.set(ex, hy_s - 2, INK)
            img.set(ex + 1, hy_s - 1, INK)
            img.set(ex + 1, hy_s - 2, INK)
            img.set(ex, hy_s - 1, INK)
    else:
        for ex in (ex0, ex1):
            img.fill_rect(ex, hy_s - 3, 2, 4, INK)
            img.set(ex, hy_s - 3, CREAM)
    # Team-colour headband with a knot at the back.
    img.fill_rect(int(hx_s - 9), int(hy_s - 6), 19, 2, T_MID)
    img.fill_rect(int(hx_s - 9), int(hy_s - 6), 19, 1, T_LITE)
    img.fill_rect(int(hx_s - 12), int(hy_s - 6), 4, 3, T_SHADE)
    arm(img, g, pose, True, T_LITE, INDIGO_DARK)


def pirate(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Parrot perched on the back shoulder.
    px_, py_ = cx - 9, top - 1
    img.ellipse(px_, py_, 4.6, 5.4, GREEN)
    img.ellipse(px_ - 1.4, py_ + 0.6, 2.8, 3.4, GREEN_LITE)
    img.circle(px_ - 0.6, py_ - 6.2, 3.8, RED)
    img.circle(px_ - 1.8, py_ - 7.2, 1.6, lit(RED, 0.35))
    poly(img, [(px_ - 4, py_ - 6), (px_ - 8, py_ - 5), (px_ - 4, py_ - 4)], GOLD)
    img.set(int(px_ - 1), int(py_ - 6), INK)
    img.fill_rect(int(px_ - 4), int(py_ + 5), 3, 4, RED_DARK)
    img.fill_rect(int(px_ + 1), int(py_ + 5), 3, 4, GOLD)
    # Team coat tail behind.
    poly(img, [(cx - 5, top + 4), (cx - 13, bottom + 2), (cx - 9, bottom + 4), (cx - 2, top + 8)], T_DEEP)
    arm(img, g, pose, False, T_SHADE, WOOD_DARK)
    legs(img, g, pose, WOOD_DARK)
    torso(img, g, belt=WOOD_DARK)
    # Gold buttons and a red sash.
    img.fill_rect(int(cx + 3), int(top + 3), 2, 2, GOLD)
    img.fill_rect(int(cx + 3), int(top + 7), 2, 2, GOLD)
    img.line(cx - 7, top + 1, cx + 7, top + 10, RED)
    img.line(cx - 7, top + 2, cx + 6, top + 10, RED_DARK)
    img.fill_rect(int(cx - 1), int(top + 10), 3, 3, GOLD)
    head(img, hx, hy, PEACH)
    blush(img, g, oy=1)
    # Red bandana and eyepatch.
    img.fill_rect(int(hx - 9), int(hy - 5), 19, 2, RED)
    img.fill_rect(int(hx - 9), int(hy - 5), 19, 1, lit(RED, 0.3))
    img.fill_rect(int(hx - 2), int(hy - 3), 5, 4, INDIGO_DARK)
    img.line(hx - 9, hy - 3, hx + 10, hy - 4, INDIGO_DARK)
    img.set(int(hx + 3), int(hy - 2), lit(INDIGO, 0.3))
    img.fill_rect(int(hx + 5), int(hy - 2), 2, 3, INK)
    img.set(int(hx + 5), int(hy - 2), CREAM)
    img.fill_rect(int(hx + 1), int(hy + 2), 2, 1, INK)
    # Beard tuft.
    poly(img, [(hx - 3, hy + 4), (hx + 7, hy + 4), (hx + 4, hy + 8), (hx, hy + 6)], GINGER)
    # Big plum tricorn with gold trim and a skull mark, above the eyes.
    poly(img, [(hx - 14, hy - 6), (hx - 10, hy - 11), (hx + 10, hy - 11), (hx + 14, hy - 6), (hx + 9, hy - 4), (hx - 9, hy - 4)], PURPLE_DARK)
    poly(img, [(hx - 10, hy - 11), (hx + 10, hy - 11), (hx + 8, hy - 8), (hx - 8, hy - 8)], PURPLE)
    img.hline(int(hx - 11), int(hy - 6), 23, GOLD)
    img.fill_rect(int(hx - 1), int(hy - 10), 3, 3, CREAM)
    img.set(int(hx - 2), int(hy - 9), CREAM)
    img.set(int(hx + 3), int(hy - 9), CREAM)
    img.set(int(hx), int(hy - 8), INDIGO_DARK)
    # Gold hook in the front hand (kept inside the frame).
    fx, fy = hand_pos(g, pose, True)
    arm(img, g, pose, True, T_LITE, WOOD_DARK)
    hx0 = min(fx, 36.5)
    img.line(hx0, fy, hx0 + 1, fy - 4, GOLD)
    img.line(hx0 + 1, fy - 4, hx0 + 4, fy - 4, GOLD)
    img.line(hx0 + 4, fy - 4, hx0 + 4, fy - 1, GOLD)
