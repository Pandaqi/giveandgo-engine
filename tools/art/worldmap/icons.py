"""Campaign UI icons: mode leaf / flame / skull, lock and check marks."""
import math

from raster import rgba
from uikit import _Image


def _mode_leaf():
    img = _Image(24, 24)
    for y in range(24):
        for x in range(24):
            dx, dy = x + 0.5 - 12, y + 0.5 - 12
            u, v = (dx - dy) * 0.7071, (dx + dy) * 0.7071
            if (u / 9.0) ** 2 + (v / 5.2) ** 2 <= 1.0:
                img.set(x, y, rgba(70, 190, 96, 255) if v < 1.5 else rgba(48, 152, 80, 255))
    img.line(5, 19, 18, 6, rgba(210, 245, 190, 255)); img.line(6, 20, 19, 7, rgba(40, 120, 66, 255))
    img.line(10, 13, 10, 9, rgba(40, 120, 66, 255)); img.line(13, 11, 17, 11, rgba(40, 120, 66, 255))
    return img


def _mode_flame():
    img = _Image(24, 24)
    for y in range(3, 23):
        t = max(0.0, min(1.0, (17 - y) / 14.0))
        half = (9.0 * (1.0 - t * t)) * (0.35 + 0.65 * math.sin(min(1.0, t * 1.3) * math.pi))
        for x in range(24):
            dx, dy = x + 0.5 - 12, y + 0.5 - 17.5
            if abs(x + 0.5 - 12) <= half:
                img.set(x, y, rgba(255, 122, 36, 255))
            if (dx / 4.6) ** 2 + (dy / 6.0) ** 2 <= 1.0:
                img.set(x, y, rgba(255, 206, 78, 255))
            elif (dx / 2.0) ** 2 + ((dy - 1.0) / 3.2) ** 2 <= 1.0:
                img.set(x, y, rgba(255, 246, 190, 255))
    img.set(10, 22, rgba(180, 60, 24, 255)); img.set(13, 22, rgba(180, 60, 24, 255))
    return img


def _mode_skull():
    img = _Image(24, 24)
    bone, shade, dark, red = rgba(238, 236, 226, 255), rgba(190, 186, 176, 255), rgba(36, 22, 40, 255), rgba(255, 86, 86, 255)
    img.circle(12, 10.5, 8.2, bone); img.fill_rect(7, 15, 10, 6, bone); img.fill_rect(7, 20, 10, 2, shade)
    for x in (10, 12, 14):
        img.set(x, 20, rgba(40, 30, 40, 255)); img.set(x, 21, rgba(40, 30, 40, 255))
    img.fill_rect(7, 8, 4, 4, dark); img.fill_rect(13, 8, 4, 4, dark); img.fill_rect(11, 13, 2, 2, dark)
    for x, y in ((8, 9), (14, 9), (5, 6), (6, 7), (18, 5)):
        img.set(x, y, red if y == 9 else rgba(160, 156, 150, 255))
    return img


def _icon_lock():
    img = _Image(16, 16)
    dark, body, light, shade = rgba(16, 18, 32, 255), rgba(232, 190, 78, 255), rgba(255, 236, 150, 255), rgba(160, 118, 44, 255)
    for y in range(2, 8):
        for x in range(4, 12):
            if (x in (4, 11)) or (y == 2 and 5 <= x <= 10):
                img.set(x, y, light if y <= 3 else dark)
    img.fill_rect(3, 7, 10, 8, body); img.rect(3, 7, 10, 8, dark); img.hline(4, 8, 8, light)
    img.hline(4, 13, 8, shade); img.fill_rect(7, 10, 2, 3, dark)
    return img


def _icon_check():
    img = _Image(16, 16)
    green, light, dark = rgba(110, 226, 128, 255), rgba(206, 255, 196, 255), rgba(18, 60, 40, 255)
    segs = [(x, 11 - abs(x - 6)) for x in range(3, 14)]
    for x, y in segs:
        img.fill_rect(x - 1, y - 1, 3, 3, dark)
    for x, y in segs:
        img.fill_rect(x, y, 2, 2, light if x < 8 else green)
    return img


def make_icons():
    """Returns {file name: Image} for the campaign mode, lock and check icons."""
    return {
        "mode_easy.png": _mode_leaf(), "mode_hard.png": _mode_flame(), "mode_pro.png": _mode_skull(),
        "icon_lock.png": _icon_lock(), "icon_check.png": _icon_check(),
    }
