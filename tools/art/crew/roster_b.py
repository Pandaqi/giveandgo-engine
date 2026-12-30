"""Crew roster B: Chef, Robot, Astronaut, Ghost, Viking, Mushroom."""
import math

from .paint import (
    CREAM, CYAN, EARTH, GINGER, GOLD, GREEN, GREEN_DARK, GREEN_LITE, INDIGO,
    INDIGO_DARK, INK, IVORY, ORANGE, ORANGE_DARK, PEACH, PINK, RED, RED_DARK, ROSE, STEEL,
    STEEL_DARK, STEEL_LITE, T_DARK, T_DEEP, T_LITE, T_MID, T_SHADE, TEAL,
    TEAL_DARK, WOOD, WOOD_DARK,
    arm, blush, collar, dim, face, hand_pos, head, legs, limb, lit, poly, torso,
)


def chef(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Team-colour neckerchief knot at the back.
    img.fill_rect(int(cx - 11), int(top - 1), 4, 4, T_SHADE)
    arm(img, g, pose, False, T_SHADE, PEACH)
    legs(img, g, pose, WOOD_DARK, T_SHADE, T_MID)
    torso(img, g, belt=None)
    # Cream apron with a team-tied waistband.
    img.fill_rect(int(cx - 2), int(top + 1), 11, 15, IVORY)
    img.fill_rect(int(cx - 2), int(top + 1), 3, 15, lit(IVORY, 0.5))
    img.fill_rect(int(cx + 7), int(top + 2), 2, 14, dim(IVORY, 0.16))
    img.fill_rect(int(cx - 6), int(top + 10), 15, 2, T_DEEP)
    img.fill_rect(int(cx + 1), int(top + 6), 6, 4, dim(IVORY, 0.12))
    # Red neckerchief at the neck.
    poly(img, [(cx - 8, top), (cx + 6, top), (cx + 1, top + 4)], RED)
    img.fill_rect(int(cx - 8), int(top), 15, 2, RED_DARK)
    head(img, hx, hy, PINK)
    # Snout and rosy cheek.
    img.ellipse(hx + 4.6, hy + 1.8, 4.2, 3.2, lit(PINK, 0.38))
    img.fill_rect(int(hx + 5), int(hy + 1), 1, 2, dim(PINK, 0.5))
    img.fill_rect(int(hx + 8), int(hy + 1), 1, 2, dim(PINK, 0.5))
    face(img, g, pose, ox=-1.0, oy=1)
    # Brown handlebar moustache.
    img.line(hx + 3, hy + 3, hx - 3, hy + 3, WOOD_DARK)
    img.line(hx + 3, hy + 3, hx + 9, hy + 3, WOOD_DARK)
    img.set(int(hx - 4), int(hy + 2), WOOD_DARK)
    img.set(int(hx + 10), int(hy + 2), WOOD_DARK)
    # Tall cream toque, raised above the eyes.
    img.fill_rect(int(hx - 8), int(hy - 8), 18, 4, IVORY)
    img.fill_rect(int(hx - 8), int(hy - 8), 18, 1, lit(IVORY, 0.5))
    img.fill_rect(int(hx - 7), int(hy - 5), 16, 1, dim(IVORY, 0.2))
    img.circle(hx - 4, hy - 9.8, 3.4, IVORY)
    img.circle(hx + 1, hy - 10.2, 3.6, IVORY)
    img.circle(hx + 6, hy - 9.4, 3.2, IVORY)
    img.circle(hx - 5, hy - 10.6, 1.9, lit(IVORY, 0.6))
    img.circle(hx, hy - 11.2, 2.1, lit(IVORY, 0.6))
    img.fill_rect(int(hx + 3), int(hy - 9.0), 4, 2, dim(IVORY, 0.16))
    # Wooden spoon held up in the front hand (bowl stays inside the frame).
    fx, fy = hand_pos(g, pose, True)
    bx = min(fx + 4.5, 35.0)
    by = max(fy - 12.0, 4.5)
    img.line(fx, fy, bx - 1, by + 1, WOOD)
    img.line(fx + 1, fy, bx, by + 1, WOOD_DARK)
    img.ellipse(bx, by, 3.4, 2.6, CREAM)
    img.ellipse(bx, by, 2.0, 1.4, dim(CREAM, 0.14))
    arm(img, g, pose, True, T_LITE, PEACH)


def robot(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Team-colour battery pack on the back.
    img.fill_rect(int(cx - 14), int(top + 2), 7, 11, T_SHADE)
    img.fill_rect(int(cx - 14), int(top + 2), 7, 2, T_LITE)
    img.fill_rect(int(cx - 13), int(top + 6), 5, 1, T_DEEP)
    img.fill_rect(int(cx - 13), int(top + 9), 5, 1, T_DEEP)
    arm(img, g, pose, False, T_SHADE, STEEL_DARK)
    legs(img, g, pose, STEEL_DARK, T_SHADE, T_MID)
    torso(img, g, belt=None)
    # Steel chest panel with lights and rivets.
    img.fill_rect(int(cx - 5), int(top + 2), 13, 9, STEEL)
    img.fill_rect(int(cx - 5), int(top + 2), 13, 2, STEEL_LITE)
    img.fill_rect(int(cx - 4), int(top + 4), 11, 1, STEEL_DARK)
    img.fill_rect(int(cx - 2), int(top + 6), 2, 2, CYAN)
    img.fill_rect(int(cx + 1), int(top + 6), 2, 2, (255, 208, 84, 255))
    img.fill_rect(int(cx + 4), int(top + 6), 2, 2, (250, 112, 112, 255))
    img.fill_rect(int(cx - 7), int(top + 3), 2, 2, T_DEEP)
    img.fill_rect(int(cx + 8), int(top + 8), 2, 2, T_DEEP)
    # Square monitor head.
    img.fill_rect(int(hx - 9), int(hy - 8), 19, 16, STEEL)
    img.fill_rect(int(hx - 9), int(hy - 8), 19, 3, STEEL_LITE)
    img.fill_rect(int(hx - 9), int(hy + 4), 19, 4, STEEL_DARK)
    img.fill_rect(int(hx - 10), int(hy - 4), 2, 4, STEEL_DARK)
    img.fill_rect(int(hx + 8), int(hy - 4), 2, 4, STEEL_DARK)
    img.fill_rect(int(hx - 6), int(hy - 5), 14, 9, INDIGO_DARK)
    img.fill_rect(int(hx - 6), int(hy - 5), 14, 1, INDIGO)
    mode = pose.get("eyes", "normal")
    ey = int(hy - 2)
    if mode == "x":
        for ex in (int(hx - 3), int(hx + 3)):
            img.fill_rect(ex, ey, 4, 2, CYAN)
            img.set(ex, ey, INDIGO_DARK)
            img.set(ex + 3, ey + 1, INDIGO_DARK)
    elif mode == "happy":
        for ex in (int(hx - 3), int(hx + 3)):
            img.fill_rect(ex, ey + 2, 4, 1, CYAN)
            img.set(ex, ey + 1, CYAN)
            img.set(ex + 3, ey + 1, CYAN)
    else:
        for ex in (int(hx - 3), int(hx + 3)):
            img.fill_rect(ex, ey, 3, 4, CYAN)
            img.fill_rect(ex, ey, 1, 1, (236, 252, 255, 255))
    img.fill_rect(int(hx - 1), int(hy + 2), 4, 1, CYAN)
    # Antenna with a glowing bulb.
    img.fill_rect(int(hx - 3), int(hy - 10), 2, 5, STEEL_DARK)
    img.circle(hx - 2, hy - 11.6, 2.2, (255, 196, 72, 255))
    img.set(int(hx - 3), int(hy - 12), (255, 244, 200, 255))
    # Clamp hand.
    fx, fy = hand_pos(g, pose, True)
    arm(img, g, pose, True, T_LITE, STEEL)
    img.fill_rect(int(fx - 1), int(fy - 2), 3, 5, STEEL_DARK)
    img.fill_rect(int(fx), int(fy - 1), 2, 3, INDIGO_DARK)


def astronaut(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Team-colour life-support pack with an orange nozzle and a hose.
    img.fill_rect(int(cx - 15), int(top + 1), 9, 14, T_MID)
    img.fill_rect(int(cx - 15), int(top + 1), 9, 3, T_LITE)
    img.fill_rect(int(cx - 15), int(top + 12), 9, 3, T_DEEP)
    img.fill_rect(int(cx - 12), int(top + 5), 4, 4, ORANGE)
    img.fill_rect(int(cx - 12), int(top + 5), 2, 2, lit(ORANGE, 0.4))
    img.fill_rect(int(cx - 12), int(bottom + 1), 4, 2, ORANGE_DARK)
    limb(img, cx - 6, top + 4, cx - 9, hy + 3, 2, STEEL_DARK)
    arm(img, g, pose, False, T_SHADE, ORANGE)
    legs(img, g, pose, ORANGE_DARK, T_SHADE, T_MID)
    torso(img, g, belt=ORANGE)
    img.fill_rect(int(cx - 1), int(top + 10), 4, 3, GOLD)
    # Chest control panel.
    img.fill_rect(int(cx - 4), int(top + 2), 9, 6, STEEL)
    img.fill_rect(int(cx - 3), int(top + 3), 3, 2, TEAL)
    img.fill_rect(int(cx + 1), int(top + 3), 2, 2, (250, 112, 112, 255))
    img.fill_rect(int(cx - 6), int(top + 6), 2, 4, T_DEEP)
    # Bubble helmet with a small green alien face inside.
    img.circle(hx, hy - 1, 11.2, TEAL_DARK)
    img.circle(hx, hy - 1, 10.2, (170, 226, 240, 255))
    img.circle(hx + 0.6, hy, 7.8, GREEN)
    img.circle(hx - 1.4, hy - 1.2, 5.4, GREEN_LITE)
    mode = pose.get("eyes", "normal")
    if mode == "happy":
        for ex in (int(hx - 2), int(hx + 3)):
            img.set(ex, hy, INK)
            img.set(ex + 1, hy - 1, INK)
            img.set(ex + 2, hy, INK)
    elif mode == "x":
        for ex in (int(hx - 2), int(hx + 3)):
            img.fill_rect(ex, hy - 1, 2, 2, INK)
    else:
        for ex in (int(hx - 2), int(hx + 3)):
            img.fill_rect(ex, hy - 2, 2, 3, INK)
            img.set(ex, hy - 2, CREAM)
    img.fill_rect(int(hx + 1), int(hy + 2), 2, 1, INK)
    img.fill_rect(int(hx - 6), int(hy + 3), 2, 2, ROSE)
    # Glass sheen and helmet collar.
    img.line(hx - 8, hy - 4, hx - 4, hy - 8, (240, 252, 255, 255))
    img.line(hx - 6, hy - 1, hx - 5, hy - 2, (240, 252, 255, 255))
    img.fill_rect(int(hx - 7), int(hy + 8), 17, 3, STEEL_DARK)
    img.fill_rect(int(hx - 5), int(hy + 8), 13, 1, STEEL_LITE)
    arm(img, g, pose, True, T_LITE, ORANGE)


def ghost(img, g, pose):
    cx, top, bottom, sw = g.cx + g.lean * 0.4, g.top, g.bottom, g.sway
    # No legs: a team-colour sheet body with a wavy hem.
    arm(img, g, pose, False, T_SHADE, T_DEEP)
    for y in range(top, 35):
        t = (y - top) / float(max(1, 35 - top))
        half = int(round(10.0 + 2.6 * math.sin(min(1.0, t * 1.3) * math.pi * 0.5)))
        x0 = int(round(cx + sw * 0.4 * t)) - half
        for x in range(x0, x0 + half * 2 + 1):
            col = T_MID
            if y <= top + 2 and x <= x0 + half:
                col = T_LITE
            elif x <= x0 + 1:
                col = T_LITE
            elif x >= x0 + half * 2 - 1:
                col = T_DEEP
            elif x >= x0 + half + 1:
                col = T_SHADE
            img.set(x, y, col)
    # Wavy hem points.
    for i in range(5):
        px_ = int(cx - 11 + i * 5 + sw * 0.6)
        img.fill_rect(px_, 35, 4, 2 + (i % 2), T_SHADE)
        img.set(px_ + 3, 36 + (i % 2), T_DEEP)
    # Round sheet hood/head blending into the body.
    hx, hy = g.head_x, g.head_y
    img.circle(hx, hy - 0.5, 10.0, T_MID)
    img.circle(hx - 2.4, hy - 2.6, 7.2, T_LITE)
    img.circle(hx + 2.6, hy + 2.0, 7.4, T_SHADE)
    img.circle(hx, hy - 0.5, 9.0, T_MID)
    img.circle(hx - 2.6, hy - 3.0, 4.6, T_LITE)
    mode = pose.get("eyes", "normal")
    ex0, ex1 = int(hx - 2), int(hx + 3)
    if mode == "x":
        for ex in (ex0, ex1):
            img.set(ex, hy - 1, INDIGO_DARK)
            img.set(ex + 1, hy, INDIGO_DARK)
            img.set(ex + 1, hy - 1, INDIGO_DARK)
            img.set(ex, hy, INDIGO_DARK)
    elif mode == "happy":
        for ex in (ex0, ex1):
            img.set(ex, hy, INDIGO_DARK)
            img.set(ex + 1, hy - 1, INDIGO_DARK)
            img.set(ex + 2, hy, INDIGO_DARK)
    else:
        for ex in (ex0, ex1):
            img.fill_rect(ex, hy - 2, 3, 4, INDIGO_DARK)
            img.set(ex, hy - 2, CREAM)
    img.fill_rect(int(hx + 1), int(hy + 3), 2, 2, INDIGO_DARK)
    img.fill_rect(int(hx - 6), int(hy + 2), 2, 1, ROSE)
    img.fill_rect(int(hx + 8), int(hy + 2), 2, 1, ROSE)
    # Gold halo floating above the hood (flat ellipse so it never clips).
    img.ellipse(hx + 0.5, hy - 11.2, 5.2, 2.8, GOLD)
    img.ellipse(hx + 0.5, hy - 11.2, 3.4, 1.5, (0, 0, 0, 0))
    img.set(int(hx - 2), int(hy - 12), lit(GOLD, 0.5))
    arm(img, g, pose, True, T_LITE, T_DEEP)


def viking(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Round wooden shield on the back.
    img.circle(cx - 10, top + 8, 7.4, STEEL_DARK)
    img.circle(cx - 10, top + 8, 6.0, WOOD)
    img.line(cx - 14, top + 5, cx - 6, top + 11, WOOD_DARK)
    img.line(cx - 6, top + 5, cx - 14, top + 11, WOOD_DARK)
    img.circle(cx - 10, top + 8, 2.2, GOLD)
    arm(img, g, pose, False, T_SHADE, WOOD_DARK)
    legs(img, g, pose, WOOD_DARK)
    torso(img, g, belt=WOOD_DARK)
    img.fill_rect(int(cx), int(top + 10), 4, 3, GOLD)
    # Fur collar.
    img.fill_rect(int(cx - 9), int(top), 19, 3, CREAM)
    for x in range(int(cx - 9), int(cx + 10), 3):
        img.set(x, top + 3, CREAM)
    head(img, hx, hy, PEACH)
    # Big ginger beard with a braid and gold band.
    poly(img, [(hx - 8, hy + 3), (hx + 9, hy + 3), (hx + 8, hy + 8), (hx + 4, hy + 11), (hx + 2, hy + 13), (hx - 1, hy + 10), (hx - 6, hy + 7)], GINGER)
    img.fill_rect(int(hx + 3), int(hy + 6), 2, 6, lit(GINGER, 0.3))
    img.fill_rect(int(hx + 1), int(hy + 11), 4, 2, GOLD)
    # Iron helm above the eyes, rim and two bone horns.
    img.ellipse(hx, hy - 6.5, 9.6, 6.0, STEEL)
    img.ellipse(hx - 2.2, hy - 8.2, 5.8, 3.0, STEEL_LITE)
    img.ellipse(hx + 2.4, hy - 5.2, 7.0, 4.2, STEEL_DARK)
    img.ellipse(hx - 0.4, hy - 7.0, 8.2, 4.6, STEEL)
    img.fill_rect(int(hx - 10), int(hy - 4), 20, 3, STEEL_DARK)
    img.fill_rect(int(hx - 9), int(hy - 4), 18, 1, STEEL_LITE)
    img.fill_rect(int(hx + 3), int(hy - 3), 2, 2, GOLD)
    # Eyes under the rim, then moustache and nose above the beard.
    face(img, g, pose, oy=1)
    img.fill_rect(int(hx + 1), int(hy + 2), 5, 2, lit(GINGER, 0.32))
    img.ellipse(hx + 4.0, hy + 2.0, 2.4, 1.8, PEACH)
    for side in (-1, 1):
        bx = hx + side * 8.0
        for i in range(5):
            t = i / 4.0
            px_ = bx + side * (t * 6.0)
            py_ = hy - 6.0 - t * 6.5 + (0.8 if i == 4 else 0.0)
            img.circle(px_, py_, 2.6 - t * 1.0, IVORY)
        img.set(int(bx + side * 4), int(hy - 11.5), lit(IVORY, 0.5))
    arm(img, g, pose, True, T_LITE, WOOD_DARK)


def mushroom(img, g, pose):
    hx, hy, cx, top, bottom = g.head_x, g.head_y, g.cx, g.top, g.bottom
    # Little green leaf sprout behind the cap.
    limb(img, hx - 2, hy - 10, hx - 4, hy - 11.5, 2, GREEN_DARK)
    img.ellipse(hx - 6.0, hy - 11.8, 3.4, 1.8, GREEN)
    img.ellipse(hx - 1.5, hy - 12.3, 3.0, 1.6, GREEN_LITE)
    arm(img, g, pose, False, T_SHADE, CREAM)
    legs(img, g, pose, WOOD_DARK, T_SHADE, T_MID)
    torso(img, g, cols=(lit(IVORY, 0.2), IVORY, dim(IVORY, 0.14), dim(IVORY, 0.28)), belt=WOOD_DARK)
    # Team-colour vest sides.
    img.fill_rect(int(cx - 11), int(top + 2), 3, 12, T_SHADE)
    img.fill_rect(int(cx + 9), int(top + 3), 3, 11, T_DEEP)
    # Cream stem face.
    head(img, hx, hy + 1, IVORY, r=7.8, light=lit(IVORY, 0.5), dark=dim(IVORY, 0.16))
    blush(img, g, color=ROSE, oy=2, ox=0.0)
    face(img, g, pose, oy=0)
    # Giant team-colour mushroom cap with cream spots and gills.
    img.ellipse(hx + 0.4, hy - 4.0, 15.4, 9.2, T_MID)
    img.ellipse(hx - 4.0, hy - 6.6, 9.4, 4.6, T_LITE)
    img.ellipse(hx + 6.0, hy - 1.8, 8.6, 5.2, T_SHADE)
    img.ellipse(hx - 1.4, hy - 5.2, 12.6, 6.6, T_MID)
    img.fill_rect(int(hx - 12), int(hy + 3), 25, 3, T_DEEP)
    img.fill_rect(int(hx - 10), int(hy + 3), 20, 1, T_SHADE)
    for x in range(int(hx - 10), int(hx + 11), 4):
        img.fill_rect(x, int(hy + 5), 2, 1, T_DARK)
    spots = ((-8.5, -5.5, 3.2, 2.3), (0.0, -8.2, 3.6, 2.4), (8.2, -5.2, 3.0, 2.1), (-2.6, -2.4, 2.6, 1.8), (6.4, -1.8, 2.2, 1.6))
    for ox, oy, rx, ry in spots:
        img.ellipse(hx + ox, hy + oy, rx, ry, CREAM)
        img.ellipse(hx + ox - 0.6, hy + oy - 0.4, rx * 0.55, ry * 0.5, lit(CREAM, 0.5))
    arm(img, g, pose, True, T_LITE, CREAM)
