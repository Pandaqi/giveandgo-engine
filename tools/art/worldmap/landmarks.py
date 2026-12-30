"""World map landmark sprites: ten 64x64 landmarks, one per level biome."""
import math

from raster import Image
from uikit import _Image
from .layout import LANDMARK, LANDMARK_COUNT

# --- Landmark sprites: ten 64x64 illustrations, one per level biome --------
def _lm_ruins():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 56
    st, sd, sl, ms = (158, 162, 176), (108, 112, 130), (204, 208, 220), (96, 160, 88)
    g.fill_rect(c - 26, b, 52, 4, sd); g.fill_rect(c - 26, b, 52, 1, st); g.fill_rect(c - 4, b - 40, 7, 4, st); g.fill_rect(c - 26, b - 37, 12, 2, ms)
    for px in (c - 21, c - 5, c + 12):
        g.fill_rect(px, b - 24, 9, 24, st); g.fill_rect(px + 6, b - 24, 3, 24, sd); g.fill_rect(px - 2, b - 28, 13, 4, sl); g.fill_rect(px - 2, b - 4, 13, 4, sd); g.fill_rect(px, b - 28, 9, 2, ms)
    g.fill_rect(c - 26, b - 36, 34, 7, sl); g.fill_rect(c - 26, b - 31, 34, 2, sd); g.fill_rect(c + 16, b - 9, 3, 9, st); g.fill_rect(c + 15, b - 10, 5, 2, sl)
    for vy in range(b - 36, b - 6, 4):
        g.set(c + 14 + int(round(math.sin(vy * 0.5) * 1.5)), vy, ms)
    for gx in (c - 28, c - 10, c + 8, c + 26):
        g.set(gx, b - 2, (64, 132, 82))
    return g


def _lm_caverns():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    rk, rd, rl = (92, 84, 120), (58, 52, 84), (138, 128, 172)
    g.ellipse(c, b - 12, 27, 15, rd); g.ellipse(c - 2, b - 14, 23, 13, rk); g.ellipse(c - 8, b - 18, 12, 7, rl)
    g.ellipse(c, b - 9, 11, 12, (24, 18, 42)); g.fill_rect(c - 11, b - 9, 22, 14, (24, 18, 42))
    for ox, oy, h, col, hot in ((-10, b + 2, 12, (120, 220, 232), (220, 250, 252)), (6, b - 2, 15, (176, 132, 240), (236, 214, 255)), (0, b + 5, 8, (120, 220, 232), (220, 250, 252))):
        for i in range(h):
            w = max(1, int((h - i) * 0.42)); g.fill_rect(c + ox - w, oy - i, w * 2, 1, col); g.set(c + ox - w, oy - i, hot)
    for ox, oy, h in ((-22, b - 6, 10), (21, b - 3, 9)):
        for i in range(h):
            w = max(1, int((h - i) * 0.4)); g.fill_rect(c + ox - w, oy - i, w * 2, 1, (96, 196, 214)); g.set(c + ox, oy - i, (214, 248, 252))
    return g


def _lm_keep():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    wl, wd, wh, rf, gl, ht = (78, 66, 84), (50, 42, 60), (112, 96, 116), (128, 44, 52), (255, 132, 46), (255, 214, 110)
    g.fill_rect(c - 26, b, 52, 4, wd); g.fill_rect(c - 26, b, 52, 1, wh)
    for tx, tw, th in ((c - 19, 11, 22), (c - 7, 14, 30), (c + 8, 11, 20)):
        g.fill_rect(tx, b - 4 - th, tw, th, wl); g.fill_rect(tx + tw - 3, b - 4 - th, 3, th, wd); g.fill_rect(tx - 1, b - 8 - th, tw + 2, 4, wh)
        for bx in range(tx + 1, tx + tw, 5):
            g.fill_rect(bx, b - 10 - th, 3, 2, wh)
        for i in range(6):
            w = max(1, int((tw + 4) * (1.0 - i / 6.0) * 0.5)); g.fill_rect(tx + tw // 2 - w, b - 12 - th - i, w * 2, 1, rf)
        for wy in range(b - th + 2, b - 8, 8):
            g.fill_rect(tx + tw // 2 - 2, wy, 4, 4, gl); g.fill_rect(tx + tw // 2 - 1, wy + 1, 2, 2, ht)
    g.fill_rect(c - 4, b - 16, 8, 12, (30, 22, 30)); g.fill_rect(c - 3, b - 12, 6, 8, gl); g.fill_rect(c - 1, b - 10, 2, 4, ht)
    return g


def _lm_spire():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    ice, idk, il = (176, 220, 244), (118, 170, 214), (240, 250, 255)
    g.ellipse(c, b, 27, 8, (206, 230, 246)); g.ellipse(c - 3, b - 2, 20, 6, (230, 244, 252))
    for sx, sw, sh, col in ((c - 15, 10, 28, idk), (c + 4, 12, 42, ice), (c - 4, 8, 22, il), (c - 25, 7, 16, ice)):
        for i in range(sh):
            w = max(1, int(sw * (1.0 - i / float(sh)) * 0.5)); g.fill_rect(sx + sw // 2 - w, b - 3 - i, w * 2, 1, col); g.set(sx + sw // 2 - w, b - 3 - i, il if col != il else (255, 255, 255))
    g.fill_rect(c + 9, b - 45, 3, 3, (255, 255, 255)); g.fill_rect(c - 14, b - 22, 2, 2, (255, 255, 255)); g.set(c + 22, b - 12, (255, 255, 255))
    return g


def _lm_citadel():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    st, sd, sl, gd = (232, 226, 206), (176, 170, 160), (255, 250, 232), (255, 206, 86)
    for ox, oy, r in ((-24, -12, 10), (22, -14, 11), (-8, -6, 10), (10, -5, 10), (-28, -2, 8), (28, -2, 8)):
        g.circle(c + ox, b + oy, r, (238, 244, 252)); g.circle(c + ox + 2, b + oy + 3, max(2, r - 4), (200, 212, 232))
    g.fill_rect(c - 13, b - 30, 26, 28, st); g.fill_rect(c - 13, b - 30, 5, 28, sl); g.fill_rect(c + 9, b - 30, 4, 28, sd); g.fill_rect(c - 18, b - 6, 36, 4, sd); g.fill_rect(c - 18, b - 6, 36, 1, sl)
    for bx in range(c - 15, c + 15, 6):
        g.fill_rect(bx, b - 35, 4, 6, sl)
    g.ellipse(c, b - 38, 13, 8, gd); g.ellipse(c - 2, b - 40, 9, 4, (255, 238, 160)); g.fill_rect(c - 10, b - 36, 20, 2, (206, 150, 52))
    g.fill_rect(c - 1, b - 54, 2, 10, sd); g.fill_rect(c + 1, b - 54, 9, 5, (255, 122, 98))
    for wx in (c - 7, c + 3):
        g.fill_rect(wx, b - 24, 4, 6, (255, 214, 110)); g.set(wx + 1, b - 22, (255, 246, 190))
    g.fill_rect(c - 3, b - 12, 6, 10, (70, 56, 66)); g.fill_rect(c - 2, b - 10, 4, 8, gd)
    return g


def _lm_galleon():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    hl, hd, hh, sl, sd, gd = (124, 86, 54), (78, 52, 38), (170, 124, 78), (234, 222, 192), (178, 164, 134), (255, 206, 86)
    for wx, ln in ((c - 26, 16), (c - 4, 20), (c + 20, 12)):
        g.fill_rect(wx, b + 3, ln, 2, (150, 212, 224)); g.fill_rect(wx + 2, b + 1, ln - 6, 1, (226, 246, 250))
    for i in range(12):
        w = 22 - i; g.fill_rect(c - w, b - 10 + i, w * 2, 2, hl if i % 3 else hd); g.fill_rect(c - w, b - 10 + i, 4, 2, hh)
    g.fill_rect(c - 23, b - 16, 44, 5, hd); g.fill_rect(c - 23, b - 16, 44, 1, hh); g.fill_rect(c - 26, b - 22, 6, 8, hd); g.fill_rect(c + 21, b - 20, 7, 6, hl)
    g.fill_rect(c - 2, b - 44, 4, 30, hd); g.fill_rect(c - 2, b - 44, 1, 30, hh); g.fill_rect(c - 12, b - 36, 24, 2, hd)
    g.fill_rect(c + 1, b - 40, 17, 15, sl); g.fill_rect(c + 1, b - 40, 17, 3, sd); g.fill_rect(c + 11, b - 30, 3, 3, sd); g.fill_rect(c - 13, b - 34, 12, 11, sd); g.fill_rect(c - 13, b - 34, 12, 2, sl)
    g.fill_rect(c + 2, b - 49, 10, 6, (196, 74, 68)); g.set(c + 5, b - 47, gd)
    for px in (c - 14, c - 6, c + 2):
        g.fill_rect(px, b - 8, 3, 3, (255, 214, 110)); g.set(px + 1, b - 7, (255, 246, 190))
    return g


def _lm_foundry():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    br, bd, st, sd, bs, gl, ht = (140, 112, 78), (98, 74, 54), (156, 160, 172), (98, 102, 116), (218, 168, 78), (255, 150, 60), (255, 224, 130)
    g.fill_rect(c - 24, b, 50, 4, sd); g.fill_rect(c - 24, b, 50, 1, st); g.fill_rect(c - 24, b - 26, 42, 4, st); g.fill_rect(c - 24, b - 26, 42, 1, (206, 210, 220))
    g.fill_rect(c - 22, b - 22, 38, 22, br); g.fill_rect(c - 22, b - 22, 4, 22, (176, 144, 104)); g.fill_rect(c + 12, b - 22, 4, 22, bd); g.fill_rect(c - 20, b - 18, 2, 14, bd); g.fill_rect(c - 2, b - 18, 2, 10, bd)
    g.fill_rect(c + 12, b - 46, 12, 22, st); g.fill_rect(c + 12, b - 46, 3, 22, (206, 210, 220)); g.fill_rect(c + 20, b - 46, 4, 22, sd); g.fill_rect(c + 10, b - 49, 16, 4, bd); g.fill_rect(c + 16, b - 48, 4, 2, gl)
    for ox, oy, r in ((18, -50, 4), (13, -53, 5), (25, -48, 5), (31, -51, 4)):
        g.circle(c + ox, b + oy, r, (222, 228, 238))
    g.circle(c - 8, b - 12, 9, bs); g.circle(c - 8, b - 12, 6, bd); g.circle(c - 8, b - 12, 4, bs); g.circle(c - 8, b - 12, 1, sd)
    for i in range(8):
        g.fill_rect(c - 9 + int(round(math.cos(i * 0.785) * 10)), b - 12 + int(round(math.sin(i * 0.785) * 10)), 3, 3, bs)
    g.fill_rect(c + 2, b - 14, 12, 14, (36, 28, 38)); g.fill_rect(c + 4, b - 11, 8, 11, gl); g.fill_rect(c + 6, b - 8, 4, 5, ht)
    for bx in (c - 16, c - 4):
        g.fill_rect(bx, b - 4, 2, 2, (255, 206, 86))
    return g


def _lm_canopy():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    tr, td, tl, orn, dk, hi, rd = (108, 72, 46), (72, 46, 32), (146, 102, 66), (226, 130, 50), (160, 82, 42), (255, 186, 86), (196, 86, 46)
    g.fill_rect(c - 10, b - 4, 20, 4, td); g.fill_rect(c - 6, b - 26, 12, 24, tr); g.fill_rect(c - 6, b - 26, 3, 24, tl); g.fill_rect(c + 3, b - 26, 3, 24, td); g.fill_rect(c - 14, b - 10, 8, 3, td); g.fill_rect(c + 6, b - 12, 8, 3, td)
    g.fill_rect(c - 4, b - 17, 8, 7, (40, 30, 34)); g.fill_rect(c - 2, b - 15, 4, 4, (255, 206, 96))
    for ox, oy, r, col in ((-16, -34, 10, dk), (14, -34, 10, dk), (0, -40, 14, dk), (-10, -38, 10, rd), (10, -38, 10, orn), (0, -34, 12, orn), (-6, -42, 8, hi), (12, -42, 7, hi)):
        g.circle(c + ox, b + oy, r, col)
    for lx in (c - 18, c + 16):
        g.fill_rect(lx, b - 28, 1, 6, (60, 44, 36)); g.fill_rect(lx - 2, b - 23, 5, 5, (255, 206, 96)); g.set(lx, b - 21, (255, 248, 200))
    for mx, mw in ((c - 15, 8), (c + 10, 6)):
        g.fill_rect(mx, b - 4, 2, 4, (232, 216, 190)); g.ellipse(mx + 1, b - 5, mw * 0.5, 2, (196, 76, 64)); g.set(mx, b - 6, (255, 236, 210))
    return g


def _lm_neon():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    dk, md, hi, pk, cy, pl = (38, 40, 74), (54, 58, 96), (96, 104, 154), (255, 90, 196), (88, 232, 255), (232, 240, 255)
    g.fill_rect(c - 26, b, 52, 4, dk); g.fill_rect(c - 26, b, 52, 1, md); g.fill_rect(c - 24, b - 18, 12, 18, md); g.fill_rect(c - 24, b - 18, 3, 18, hi); g.fill_rect(c + 11, b - 24, 13, 24, md); g.fill_rect(c + 11, b - 24, 3, 24, hi)
    g.fill_rect(c - 10, b - 38, 20, 38, dk); g.fill_rect(c - 10, b - 38, 4, 38, md); g.fill_rect(c + 6, b - 38, 4, 38, md); g.fill_rect(c - 12, b - 40, 24, 3, hi)
    for wx, wy, col in ((c - 6, b - 34, pk), (c + 1, b - 34, cy), (c - 6, b - 26, cy), (c + 1, b - 26, pk), (c - 22, b - 15, cy), (c - 17, b - 15, pk), (c - 22, b - 10, pk), (c - 17, b - 10, cy), (c + 14, b - 21, pk), (c + 19, b - 21, cy), (c + 14, b - 15, cy), (c + 19, b - 15, pk)):
        g.fill_rect(wx, wy, 4, 5, col); g.set(wx + 1, wy + 1, pl)
    g.rect(c - 8, b - 21, 16, 9, pk); g.fill_rect(c - 5, b - 18, 10, 2, pl); g.fill_rect(c - 5, b - 15, 6, 1, pk); g.fill_rect(c - 1, b - 48, 2, 8, hi); g.fill_rect(c - 2, b - 51, 4, 4, pk); g.rect(c - 15, b - 45, 30, 5, cy)
    g.fill_rect(c - 3, b - 8, 6, 8, cy); g.fill_rect(c - 1, b - 6, 2, 6, pl)
    return g


def _lm_caravan():
    g, c, b = _Image(LANDMARK, LANDMARK), 32, 58
    sn, sd, sl, dm, dd, dh, gd, tn, cr = (226, 192, 124), (176, 138, 84), (248, 222, 162), (64, 178, 176), (38, 124, 132), (154, 234, 226), (255, 206, 96), (186, 74, 70), (246, 232, 204)
    g.fill_rect(c - 26, b, 52, 4, sd); g.fill_rect(c - 26, b, 52, 1, sl); g.fill_rect(c - 20, b - 15, 34, 15, sn); g.fill_rect(c - 20, b - 15, 4, 15, sl); g.fill_rect(c + 10, b - 15, 4, 15, sd)
    for bx in range(c - 18, c + 12, 7):
        g.fill_rect(bx, b - 19, 4, 4, sl)
    g.ellipse(c - 3, b - 19, 12, 9, dm); g.ellipse(c - 6, b - 21, 7, 4, dh); g.fill_rect(c - 14, b - 18, 22, 2, dd); g.fill_rect(c - 4, b - 31, 2, 5, gd); g.fill_rect(c - 6, b - 30, 6, 2, gd)
    for ax in (c - 15, c - 6):
        g.fill_rect(ax, b - 11, 5, 9, (40, 30, 40)); g.ellipse(ax + 2, b - 11, 2.5, 2.5, (40, 30, 40)); g.fill_rect(ax + 1, b - 7, 3, 5, gd if ax == c - 6 else dm)
    g.fill_rect(c + 15, b - 34, 7, 34, sn); g.fill_rect(c + 15, b - 34, 2, 34, sl); g.fill_rect(c + 20, b - 34, 2, 34, sd); g.fill_rect(c + 13, b - 26, 11, 3, sd); g.fill_rect(c + 13, b - 26, 11, 1, gd); g.ellipse(c + 18, b - 36, 5, 4, dm); g.fill_rect(c + 17, b - 42, 2, 4, gd)
    g.fill_rect(c + 16, b - 18, 4, 6, (40, 30, 40)); g.fill_rect(c + 17, b - 16, 2, 4, (255, 214, 110))
    for i in range(10):
        g.fill_rect(c - 25 + i * 2, b - 24, 4, 4, tn if i % 2 else cr)
    g.fill_rect(c - 26, b - 25, 20, 2, tn); g.fill_rect(c - 26, b - 24, 3, 9, sd); g.fill_rect(c - 10, b - 24, 3, 9, sd)
    for gx in (c - 23, c - 15):
        g.fill_rect(gx, b - 16, 3, 3, gd); g.fill_rect(gx, b - 10, 4, 3, (186, 112, 64))
    return g


def make_landmarks():
    sheet = Image(LANDMARK * LANDMARK_COUNT, LANDMARK)
    painters = (_lm_ruins, _lm_caverns, _lm_keep, _lm_spire, _lm_citadel, _lm_galleon, _lm_foundry, _lm_canopy, _lm_neon, _lm_caravan)
    for i, painter in enumerate(painters):
        sheet.blit(painter(), i * LANDMARK, 0, blend=False)
    return sheet
