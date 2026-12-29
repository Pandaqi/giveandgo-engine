"""Tiny RGBA raster toolkit (stdlib only): shapes, blits and a PNG writer.

Colours are (r, g, b, a) tuples with 0-255 channels. Pixel-art draws use
`set` (overwrite, crisp edges); glows and shadows use `blend` (alpha over).
"""
import math
import os
import struct
import zlib


def clamp8(v):
    return 0 if v < 0 else 255 if v > 255 else int(v)


def rgba(r, g, b, a=255):
    return (clamp8(r), clamp8(g), clamp8(b), clamp8(a))


def gray(v, a=255):
    g = clamp8(v)
    return (g, g, g, clamp8(a))


def mix(c1, c2, t):
    return (
        clamp8(c1[0] + (c2[0] - c1[0]) * t),
        clamp8(c1[1] + (c2[1] - c1[1]) * t),
        clamp8(c1[2] + (c2[2] - c1[2]) * t),
        clamp8(c1[3] + (c2[3] - c1[3]) * t),
    )


def shade(c, factor, alpha=None):
    return (
        clamp8(c[0] * factor),
        clamp8(c[1] * factor),
        clamp8(c[2] * factor),
        clamp8(c[3] if alpha is None else alpha),
    )


def with_alpha(c, a):
    return (c[0], c[1], c[2], clamp8(a))


def darken(c, amount=40):
    return (clamp8(c[0] - amount), clamp8(c[1] - amount), clamp8(c[2] - amount), c[3])


def lighten(c, amount=40):
    return (clamp8(c[0] + amount), clamp8(c[1] + amount), clamp8(c[2] + amount), c[3])


class Image:
    def __init__(self, w, h, fill=(0, 0, 0, 0)):
        self.w = int(w)
        self.h = int(h)
        self.px = bytearray(bytes(fill) * (self.w * self.h))

    def copy(self):
        out = Image(self.w, self.h)
        out.px = bytearray(self.px)
        return out

    def inside(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def get(self, x, y):
        if not self.inside(x, y):
            return (0, 0, 0, 0)
        i = (y * self.w + x) * 4
        return (self.px[i], self.px[i + 1], self.px[i + 2], self.px[i + 3])

    def set(self, x, y, c):
        if not self.inside(x, y):
            return
        i = (y * self.w + x) * 4
        self.px[i] = c[0]
        self.px[i + 1] = c[1]
        self.px[i + 2] = c[2]
        self.px[i + 3] = c[3]

    def blend(self, x, y, c):
        if not self.inside(x, y) or c[3] == 0:
            return
        if c[3] == 255:
            self.set(x, y, c)
            return
        d = self.get(x, y)
        sa = c[3] / 255.0
        da = d[3] / 255.0
        oa = sa + da * (1.0 - sa)
        if oa <= 0.0:
            self.set(x, y, (0, 0, 0, 0))
            return
        self.set(x, y, (
            clamp8((c[0] * sa + d[0] * da * (1.0 - sa)) / oa),
            clamp8((c[1] * sa + d[1] * da * (1.0 - sa)) / oa),
            clamp8((c[2] * sa + d[2] * da * (1.0 - sa)) / oa),
            clamp8(oa * 255.0),
        ))

    def fill(self, c):
        self.px = bytearray(bytes(c) * (self.w * self.h))

    def fill_rect(self, x, y, w, h, c, blend=False):
        x0, y0 = int(x), int(y)
        for yy in range(y0, y0 + int(h)):
            for xx in range(x0, x0 + int(w)):
                if blend:
                    self.blend(xx, yy, c)
                else:
                    self.set(xx, yy, c)

    def rect(self, x, y, w, h, c):
        x, y, w, h = int(x), int(y), int(w), int(h)
        for xx in range(x, x + w):
            self.set(xx, y, c)
            self.set(xx, y + h - 1, c)
        for yy in range(y, y + h):
            self.set(x, yy, c)
            self.set(x + w - 1, yy, c)

    def hline(self, x, y, length, c):
        for xx in range(int(x), int(x) + int(length)):
            self.set(xx, int(y), c)

    def vline(self, x, y, length, c):
        for yy in range(int(y), int(y) + int(length)):
            self.set(int(x), yy, c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.set(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def ellipse(self, cx, cy, rx, ry, c, blend=False):
        if rx <= 0 or ry <= 0:
            return
        for yy in range(int(math.floor(cy - ry)), int(math.ceil(cy + ry))):
            for xx in range(int(math.floor(cx - rx)), int(math.ceil(cx + rx))):
                dx = (xx + 0.5 - cx) / rx
                dy = (yy + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    if blend:
                        self.blend(xx, yy, c)
                    else:
                        self.set(xx, yy, c)

    def circle(self, cx, cy, r, c, blend=False):
        self.ellipse(cx, cy, r, r, c, blend)

    def ring(self, cx, cy, r_in, r_out, c, blend=False):
        for yy in range(int(math.floor(cy - r_out)), int(math.ceil(cy + r_out))):
            for xx in range(int(math.floor(cx - r_out)), int(math.ceil(cx + r_out))):
                dx = xx + 0.5 - cx
                dy = yy + 0.5 - cy
                dist = math.sqrt(dx * dx + dy * dy)
                if r_in <= dist <= r_out:
                    if blend:
                        self.blend(xx, yy, c)
                    else:
                        self.set(xx, yy, c)

    def blit(self, src, ox, oy, tint=None, blend=True):
        ox, oy = int(ox), int(oy)
        for y in range(src.h):
            for x in range(src.w):
                c = src.get(x, y)
                if c[3] == 0:
                    continue
                if tint is not None:
                    c = (c[0] * tint[0] // 255, c[1] * tint[1] // 255, c[2] * tint[2] // 255, c[3] * tint[3] // 255)
                if blend:
                    self.blend(ox + x, oy + y, c)
                else:
                    self.set(ox + x, oy + y, c)

    def blit_flipped(self, src, ox, oy, tint=None):
        flipped = src.flip_h()
        self.blit(flipped, ox, oy, tint)

    def flip_h(self):
        out = Image(self.w, self.h)
        for y in range(self.h):
            for x in range(self.w):
                out.set(self.w - 1 - x, y, self.get(x, y))
        return out

    def scale(self, factor):
        if factor == 1:
            return self.copy()
        out = Image(self.w * factor, self.h * factor)
        for y in range(self.h):
            for x in range(self.w):
                c = self.get(x, y)
                if c[3] == 0:
                    continue
                for sy in range(factor):
                    for sx in range(factor):
                        out.set(x * factor + sx, y * factor + sy, c)
        return out

    def to_png(self):
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            raw.extend(self.px[y * stride:(y + 1) * stride])

        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

        header = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))

    def save(self, path):
        """Writes the PNG only when its bytes differ from the file on disk."""
        directory = os.path.dirname(path)
        if directory:
            os.makedirs(directory, exist_ok=True)
        data = self.to_png()
        if os.path.isfile(path):
            with open(path, "rb") as handle:
                if handle.read() == data:
                    return False
        with open(path, "wb") as handle:
            handle.write(data)
        return True


def sheet(frames, frame_w, frame_h):
    """Packs frames left to right into one sprite sheet image."""
    out = Image(frame_w * len(frames), frame_h)
    for index, frame in enumerate(frames):
        out.blit(frame, index * frame_w, 0, blend=False)
    return out


def outline(img, color, alpha=255, diagonal=False):
    """Adds a 1px outline around every opaque pixel of img, in place."""
    edge = with_alpha(color, alpha)
    neighbours = [(-1, 0), (1, 0), (0, -1), (0, 1)]
    if diagonal:
        neighbours += [(-1, -1), (1, -1), (-1, 1), (1, 1)]
    marks = []
    for y in range(img.h):
        for x in range(img.w):
            if img.get(x, y)[3] != 0:
                continue
            for dx, dy in neighbours:
                if img.inside(x + dx, y + dy) and img.get(x + dx, y + dy)[3] > 128:
                    marks.append((x, y))
                    break
    for x, y in marks:
        img.set(x, y, edge)
    return img


def speckle(img, rng, color, count, bounds=None):
    """Sprinkles single pixels inside opaque areas (texture noise)."""
    x0, y0, x1, y1 = bounds if bounds else (0, 0, img.w, img.h)
    for _ in range(count):
        x = rng.randrange(x0, x1)
        y = rng.randrange(y0, y1)
        if img.get(x, y)[3] > 0:
            img.set(x, y, color)
