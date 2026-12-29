"""Pixel-art sprites: players, ball, enemies, arcade target and core FX art.

Tinted sprites are drawn in neutral white/gray values; the game multiplies
them with colours from data resources (PlayerTune, BallSpec, EnemySpec).
"""
import math
import random

from raster import Image, sheet, outline, gray, rgba, with_alpha, mix, shade, speckle

from player_sprites import make_players, make_players_compact

OUT = gray(36)
INK = gray(50)
LITE = gray(250)
MID = gray(214)
SHADE = gray(170)
DEEP = gray(124)
FACE = gray(236)
WHITE = gray(255)

def _ball_frame(size, r):
    """One ball size variant drawn for radius `r` inside a `size` frame."""
    img = Image(size, size)
    c = size / 2.0
    k = r / 15.6
    img.circle(c, c, r, LITE)
    for i in range(5):
        angle = i * math.tau / 5.0 - 0.4
        img.ellipse(c + math.cos(angle) * 10.4 * k, c + math.sin(angle) * 10.4 * k, max(0.9, 3.4 * k), max(0.9, 3.4 * k), SHADE)
    img.ellipse(c, c, max(1.2, 5.2 * k), max(1.2, 5.2 * k), DEEP)
    for y in range(size):
        for x in range(size):
            dx = x + 0.5 - c
            dy = y + 0.5 - c
            if dx * dx + dy * dy <= r * r and (dx + dy) > 9.5 * k:
                img.set(x, y, shade(img.get(x, y), 0.72))
    img.ring(c, c, max(0.5, r - 1.0), r + 0.4, INK)
    img.ellipse(c - 6.0 * k, c - 7.5 * k, max(1.0, 3.6 * k), max(0.8, 2.2 * k), WHITE)
    img.set(int(c - 9 * k), int(c - 4 * k), WHITE)
    return img


BALL_SIZE_RADII = (10.0, 12.5, 16.0, 18.5, 21.0)


def make_ball_sizes():
    """Five growing ball variants (matches BallTune.size_scales)."""
    return sheet([_ball_frame(48, r) for r in BALL_SIZE_RADII], 48, 48)


def make_ball(size=40):
    img = Image(size, size)
    c = size / 2.0
    r = 15.6
    img.circle(c, c, r, LITE)
    for i in range(5):
        angle = i * math.tau / 5.0 - 0.4
        img.ellipse(c + math.cos(angle) * 10.4, c + math.sin(angle) * 10.4, 3.4, 3.4, SHADE)
    img.ellipse(c, c, 5.2, 5.2, DEEP)
    for y in range(size):
        for x in range(size):
            dx = x + 0.5 - c
            dy = y + 0.5 - c
            if dx * dx + dy * dy <= r * r and (dx + dy) > 9.5:
                img.set(x, y, shade(img.get(x, y), 0.72))
    img.ring(c, c, r - 1.0, r + 0.4, INK)
    img.ellipse(c - 6.0, c - 7.5, 3.6, 2.2, WHITE)
    img.set(int(c - 9), int(c - 4), WHITE)
    return img


def _slime(phase):
    """Side-view slime facing right: the dome leans and drags a tail left."""
    img = Image(44, 36)
    rx = (15.0, 14.0, 16.0, 14.5)[phase]
    ry = (11.0, 13.0, 10.0, 12.5)[phase]
    cx, bottom = 20.0, 32.0
    cy = bottom - ry
    img.ellipse(cx - rx + 5.0, bottom - 3.0, 6.0, 2.8, SHADE)
    img.ellipse(cx, cy, rx, ry, MID)
    img.ellipse(cx + rx - 4.0, bottom - ry * 0.45, 5.0, ry * 0.5, MID)
    img.ellipse(cx - 3.0, cy - 2.5, max(1.0, rx - 5.0), max(1.0, ry - 4.0), LITE)
    img.ellipse(cx + 2.0, bottom - 2.5, rx - 4.0, 2.2, SHADE)
    img.ellipse(cx + 5.5, cy - 1.0, 2.4, 3.2, INK)
    img.ellipse(cx + 10.5, cy - 0.5, 1.6, 2.6, INK)
    img.set(int(cx + 5), int(cy) - 2, LITE)
    img.set(int(cx + 10), int(cy) - 2, MID)
    img.fill_rect(int(cx + 7), int(cy) + 4, 4, 1, INK)
    img.set(int(cx + 6), int(cy) + 3, INK)
    outline(img, OUT)
    return img


def make_slime():
    return sheet([_slime(i) for i in range(4)], 44, 36)


def _fill_poly(img, points, col):
    w, h = img.w, img.h
    for y in range(h):
        for x in range(w):
            if _point_in_poly(x + 0.5, y + 0.5, points):
                img.set(x, y, col)


def _bat(phase):
    """Side-view bat flying right: wings trail back, head and ears lead."""
    img = Image(48, 36)
    wy = (-6, -2, 3, -1)[phase]
    cx, cy = 28.0, 18.0
    far = [(25, 13), (9, 12 + wy * 0.6), (12, 18 + wy * 0.7), (18, 19 + wy * 0.5), (24, 17)]
    _fill_poly(img, far, DEEP)
    near = [(27, 15), (4, 6 + wy), (7, 16 + wy), (12, 17 + wy * 0.6), (16, 23 + wy * 0.5), (25, 22)]
    _fill_poly(img, near, SHADE)
    img.line(27, 15, 4, 6 + wy, MID)
    img.line(27, 15, 7, 16 + wy, DEEP)
    img.fill_rect(22, 25, 1, 3, DEEP)
    img.fill_rect(25, 26, 1, 3, DEEP)
    img.ellipse(cx, cy + 2.0, 8.0, 7.0, MID)
    img.circle(cx + 2.0, cy - 4.0, 5.6, MID)
    img.fill_rect(25, 7, 3, 6, DEEP)
    img.fill_rect(29, 6, 3, 6, DEEP)
    img.ellipse(cx - 1.0, cy + 3.0, 4.0, 4.0, LITE)
    img.ellipse(cx + 6.0, cy - 3.0, 2.2, 2.6, LITE)
    img.fill_rect(32, 13, 2, 2, INK)
    img.set(35, 17, WHITE)
    img.set(34, 18, WHITE)
    outline(img, OUT)
    return img


def _point_in_poly(px, py, points):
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


def make_bat():
    return sheet([_bat(i) for i in range(4)], 48, 36)


def _shellback(phase):
    """Side-view shellback walking right: domed shell, head and snout lead."""
    img = Image(48, 40)
    bob = (0, -1, 0, 1)[phase]
    for index, lx in enumerate((12, 18, 28, 34)):
        lift = 1 if (index + phase) % 2 == 0 else 0
        img.fill_rect(lx - 2, 32 + bob - lift, 4, 5, DEEP)
    img.circle(39.0, 28.0 + bob, 4.8, MID)
    img.ellipse(42.0, 30.0 + bob, 2.6, 1.8, MID)
    img.fill_rect(40, 26 + bob, 2, 2, INK)
    img.set(43, 30 + bob, INK)
    img.ellipse(21.0, 24.0 + bob, 16.0, 12.0, MID)
    img.ellipse(21.0, 26.0 + bob, 12.5, 8.5, SHADE)
    img.ellipse(20.0, 23.0 + bob, 11.0, 7.5, MID)
    img.ellipse(19.0, 22.0 + bob, 6.0, 4.5, SHADE)
    img.line(14, 14 + bob, 8, 30 + bob, DEEP)
    img.line(22, 12 + bob, 18, 34 + bob, DEEP)
    img.line(30, 13 + bob, 30, 32 + bob, DEEP)
    img.ellipse(12.0, 21.0 + bob, 4.0, 5.0, LITE)
    img.line(5, 28 + bob, 2, 25 + bob, MID)
    img.hline(6, 34 + bob, 32, DEEP)
    outline(img, OUT)
    return img


def make_shellback():
    return sheet([_shellback(i) for i in range(4)], 48, 40)


def _spitter(phase):
    """Side-view spitter facing right: root base, stem and a snout mouth."""
    img = Image(44, 44)
    mouth_rx = (3.2, 4.8, 5.8, 4.2)[phase]
    for lx in (13, 30):
        img.ellipse(lx, 39.0, 5.5, 3.0, SHADE)
    img.fill_rect(17, 24, 6, 16, SHADE)
    img.fill_rect(19, 24, 2, 16, DEEP)
    img.circle(23.0, 17.0, 11.0, MID)
    img.ellipse(19.0, 13.0, 5.5, 4.5, LITE)
    img.ellipse(33.0, 19.0, 5.0, mouth_rx + 1.4, DEEP)
    img.ellipse(35.0, 19.0, 2.6, mouth_rx, INK)
    img.circle(25.0, 10.0, 3.0, LITE)
    img.circle(31.0, 11.0, 2.4, LITE)
    img.fill_rect(26, 9, 2, 3, INK)
    img.fill_rect(31, 10, 2, 2, INK)
    outline(img, OUT)
    return img


def make_spitter():
    return sheet([_spitter(i) for i in range(4)], 44, 44)


def _grub(phase):
    """Side-view bramble grub facing right: segmented body and thorny back."""
    img = Image(44, 28)
    hump = (0, 2, 0, -1)[phase]
    for index, lx in enumerate((10, 17, 24, 31)):
        lift = 1 if (index + phase) % 2 == 0 else 0
        img.fill_rect(lx, 23 - lift, 3, 4, DEEP)
    for i in range(6):
        t = i / 5.0
        cx = 8.0 + t * 28.0
        cy = 16.0 + math.sin((t * 2.2 + phase * 0.25) * math.tau) * 2.0 + hump * 0.4
        r = 5.5 - abs(t - 0.55) * 2.0
        img.circle(cx, cy, r, SHADE if i % 2 == 0 else MID)
    for i in range(3):
        tx = 14 + i * 8 + (phase % 2) * 2
        img.line(tx, 11 + hump, tx + 2, 5, DEEP)
    img.circle(37.0, 16.0 + hump * 0.5, 6.2, MID)
    img.ellipse(39.0, 13.0 + hump * 0.5, 3.0, 2.2, LITE)
    img.fill_rect(39, 14 + hump, 2, 2, INK)
    img.set(43, 18 + hump, INK)
    img.line(5, 15, 2, 11, DEEP)
    img.circle(2.0, 10.0, 2.0, SHADE)
    outline(img, OUT)
    return img


def make_grub():
    return sheet([_grub(i) for i in range(4)], 44, 28)


def _mole(phase):
    """Side-view digger mole facing right: stout body, big claws and snout."""
    img = Image(46, 36)
    bob = (0, -1, 0, 1)[phase]
    for index, lx in enumerate((13, 32)):
        lift = 1 if (index + phase) % 2 == 0 else 0
        img.fill_rect(lx - 3, 30 + bob - lift, 6, 4, DEEP)
    img.ellipse(21.0, 22.0 + bob, 13.5, 11.0, MID)
    img.ellipse(19.0, 20.0 + bob, 8.5, 6.5, SHADE)
    img.ellipse(22.0, 28.0 + bob, 9.0, 3.5, LITE)
    img.circle(35.0, 20.0 + bob, 7.5, MID)
    img.ellipse(42.0, 22.0 + bob, 3.2, 2.6, SHADE)
    img.circle(44.0, 21.0 + bob, 1.6, DEEP)
    img.circle(37.0, 17.0 + bob, 2.0, INK)
    img.set(37, 16 + bob, LITE)
    claw = (0, 2, 3, 1)[phase]
    for i in range(3):
        img.line(31 + i * 2, 27 + bob, 37 + i * 3, 30 + claw, DEEP)
    img.ellipse(38.0, 27.0 + bob, 4.0, 2.2, SHADE)
    img.ellipse(13.0, 15.0 + bob, 3.0, 2.4, DEEP)
    img.ellipse(20.0, 12.0 + bob, 2.6, 2.0, DEEP)
    outline(img, OUT)
    return img


def make_mole():
    return sheet([_mole(i) for i in range(4)], 46, 36)


def _crow(phase):
    """Side-view storm crow flying right: wings beat, beak and tail lead."""
    img = Image(48, 36)
    wy = (-7, -2, 4, -1)[phase]
    cx, cy = 24.0, 18.0
    far = [(20, 16), (6, 13 + wy * 0.5), (9, 20 + wy * 0.4), (20, 21)]
    _fill_poly(img, far, DEEP)
    img.ellipse(cx, cy + 2.0, 10.5, 7.5, MID)
    img.ellipse(cx - 2.0, cy + 3.0, 6.0, 4.5, SHADE)
    img.circle(cx + 8.0, cy - 4.0, 5.6, MID)
    _fill_poly(img, [(cx + 12, cy - 6), (cx + 18, cy - 4), (cx + 12, cy - 2)], DEEP)
    img.fill_rect(int(cx) + 8, int(cy) - 6, 2, 2, INK)
    near = [(cx - 1, cy - 1), (cx - 6, cy + wy - 4), (cx + 1, cy + wy - 6), (cx + 6, cy + wy - 2), (cx + 3, cy + 1)]
    _fill_poly(img, near, SHADE)
    img.line(cx - 1, cy - 1, cx + 1, cy + wy - 6, MID)
    img.fill_rect(22, 27, 1, 3, DEEP)
    img.fill_rect(26, 27, 1, 3, DEEP)
    outline(img, OUT)
    return img


def make_crow():
    return sheet([_crow(i) for i in range(4)], 48, 36)


def _wisp(phase):
    """Side-view hush wisp: glowing hood with two eyes and a trailing flame."""
    img = Image(40, 40)
    sway = (-3, 0, 3, 1)[phase]
    tail = [(22, 22), (16 + sway, 34), (20, 38), (25, 33), (27, 24)]
    _fill_poly(img, tail, SHADE)
    img.circle(22.0, 17.0, 11.0, MID)
    img.ellipse(19.0, 12.0, 6.0, 4.5, LITE)
    img.ellipse(27.0, 17.0, 5.0, 5.5, SHADE)
    img.ellipse(26.0, 15.0, 2.6, 3.4, INK)
    img.ellipse(32.0, 15.0, 2.2, 3.0, INK)
    img.set(26, 13, LITE)
    img.set(32, 13, MID)
    img.circle(9.0 + sway * 0.5, 8.0 + phase % 2, 2.2, LITE)
    img.ellipse(24.0, 25.0, 9.0, 3.0, SHADE)
    outline(img, OUT)
    return img


def make_wisp():
    return sheet([_wisp(i) for i in range(4)], 40, 40)


def _pod(phase):
    """Side-view puff pod: plump balloon with leaf valve and spots."""
    img = Image(40, 40)
    pulse = (0.0, 1.0, 2.0, 1.0)[phase]
    img.line(20, 8, 20, 3 + int(pulse), DEEP)
    img.ellipse(16.0, 4.0 + pulse * 0.5, 3.0, 1.8, SHADE)
    img.ellipse(24.0, 4.0 + pulse * 0.5, 3.0, 1.8, SHADE)
    rx, ry = 14.0 + pulse * 0.6, 13.0 + pulse * 0.6
    img.ellipse(20.0, 22.0, rx, ry, MID)
    img.ellipse(14.0, 16.0, 5.5, 4.0, LITE)
    img.ellipse(20.0, 33.0, 7.0, 2.5, SHADE)
    img.circle(26.0, 20.0, 2.6, SHADE)
    img.circle(17.0, 27.0, 2.2, SHADE)
    img.circle(27.0, 28.0, 1.8, SHADE)
    img.ellipse(23.0, 21.0, 1.6, 2.2, INK)
    img.ellipse(29.0, 21.0, 1.6, 2.2, INK)
    img.fill_rect(25, 25, 3, 1, DEEP)
    img.fill_rect(18, 35, 4, 2, DEEP)
    outline(img, OUT)
    return img


def make_pod():
    return sheet([_pod(i) for i in range(4)], 40, 40)


def make_target():
    frames = []
    crimson = rgba(214, 52, 74)
    cream = rgba(252, 246, 232)
    gold = rgba(255, 204, 64)
    rim = rgba(64, 26, 40)
    for phase in range(4):
        img = Image(64, 64)
        c = 32.0
        if phase > 0:
            pulse_r = (24.5, 27.5, 30.5)[phase - 1]
            img.ring(c, c, pulse_r, pulse_r + 2.2, with_alpha(rgba(255, 236, 170), 150 - phase * 34))
        img.circle(c, c, 24.0, rim)
        img.circle(c, c, 22.0, crimson)
        img.circle(c, c, 17.5, cream)
        img.circle(c, c, 13.0, crimson)
        img.circle(c, c, 8.5, cream)
        img.circle(c, c, 4.6, gold)
        img.ellipse(c - 8.0, c - 10.0, 6.0, 3.0, with_alpha(cream, 150))
        img.fill_rect(31, 30, 2, 4, rgba(150, 30, 48))
        frames.append(img)
    return sheet(frames, 64, 64)


def make_particle_dot():
    img = Image(8, 8)
    for y in range(8):
        for x in range(8):
            d = math.hypot(x + 0.5 - 4.0, y + 0.5 - 4.0)
            if d <= 3.6:
                img.set(x, y, with_alpha(WHITE, 255 if d <= 2.6 else 160))
    return img


def make_particle_star():
    img = Image(16, 16)
    for i in range(16):
        img.set(7, i, WHITE)
        img.set(8, i, WHITE)
        img.set(i, 7, WHITE)
        img.set(i, 8, WHITE)
    for d in range(-2, 3):
        img.set(7 + d, 7 + d, WHITE)
        img.set(8 - d, 7 + d, WHITE)
    return img


def make_particle_confetti():
    img = Image(8, 12)
    img.fill_rect(1, 0, 6, 12, WHITE)
    img.fill_rect(2, 2, 2, 3, gray(190))
    return img


def make_particle_ring():
    img = Image(64, 64)
    for y in range(64):
        for x in range(64):
            d = math.hypot(x + 0.5 - 32.0, y + 0.5 - 32.0)
            if 26.0 <= d <= 30.0:
                img.set(x, y, with_alpha(WHITE, 255))
            elif 23.0 <= d < 26.0 or 30.0 < d <= 32.0:
                img.set(x, y, with_alpha(WHITE, 110))
    return img


def make_shadow():
    img = Image(48, 16)
    for y in range(16):
        for x in range(48):
            dx = (x + 0.5 - 24.0) / 18.0
            dy = (y + 0.5 - 8.0) / 5.0
            d = dx * dx + dy * dy
            if d <= 1.0:
                img.set(x, y, (0, 0, 0, int(120 * (1.0 - d * 0.55))))
    return img


def make_icon_heart():
    img = Image(24, 24)
    img.circle(7.6, 8.4, 5.4, WHITE)
    img.circle(16.4, 8.4, 5.4, WHITE)
    for y in range(9, 22):
        t = (y - 9) / 12.0
        half = int(round(9.5 * (1.0 - t) ** 0.85)) + 1
        img.fill_rect(12 - half, y, half * 2, 1, WHITE)
    img.circle(6.0, 6.2, 1.8, gray(205))
    return img


def make_icon_shield():
    img = Image(24, 24)
    for y in range(2, 22):
        t = (y - 2) / 19.0
        if t < 0.5:
            half = 9.0 - t * 2.0
        else:
            half = 8.0 * (1.0 - (t - 0.5) * 2.0) ** 0.7
        x0 = int(round(12 - half))
        x1 = int(round(12 + half))
        img.fill_rect(x0, y, max(1, x1 - x0), 1, WHITE)
    img.fill_rect(11, 5, 2, 12, gray(200))
    img.fill_rect(8, 8, 2, 2, gray(200))
    return img


def make_icon_speed():
    img = Image(24, 24)
    bolt = [(14, 1), (5, 13), (11, 13), (8, 23), (19, 10), (13, 10)]
    for y in range(24):
        for x in range(24):
            if _point_in_poly(x + 0.5, y + 0.5, bolt):
                img.set(x, y, WHITE)
    img.set(13, 4, gray(200))
    img.set(12, 5, gray(200))
    return img


def write_all(root):
    """Writes every sprite file under root (the project folder); returns a summary."""
    import os

    changed = []
    total = 0

    def save(img, relative):
        nonlocal total
        total += 1
        if img.save(os.path.join(root, relative)):
            changed.append(os.path.basename(relative))

    save(make_players(), "modules/players/art/players.png")
    save(make_players_compact(), "modules/players/art/players-compact.png")
    save(make_ball(), "modules/balls/art/ball.png")
    save(make_ball_sizes(), "modules/balls/art/ball-sizes.png")
    save(make_slime(), "modules/enemies/art/slime.png")
    save(make_bat(), "modules/enemies/art/bat.png")
    save(make_shellback(), "modules/enemies/art/shellback.png")
    save(make_spitter(), "modules/enemies/art/spitter.png")
    save(make_grub(), "modules/enemies/art/grub.png")
    save(make_mole(), "modules/enemies/art/mole.png")
    save(make_crow(), "modules/enemies/art/crow.png")
    save(make_wisp(), "modules/enemies/art/wisp.png")
    save(make_pod(), "modules/enemies/art/pod.png")
    save(make_target(), "modules/arcade/art/target.png")
    save(make_particle_dot(), "core/art/particle-dot.png")
    save(make_particle_star(), "core/art/particle-star.png")
    save(make_particle_confetti(), "core/art/particle-confetti.png")
    save(make_particle_ring(), "core/art/particle-ring.png")
    save(make_shadow(), "core/art/shadow.png")
    save(make_icon_heart(), "core/art/icon-heart.png")
    save(make_icon_shield(), "core/art/icon-shield.png")
    save(make_icon_speed(), "core/art/icon-speed.png")
    return "%d files (%d rewritten: %s)" % (total, len(changed), ", ".join(changed) if changed else "none")
