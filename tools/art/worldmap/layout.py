"""World map layout: the editable ASCII biome grid and its resolved layers.

modules/campaign/data/world-map-layout.json is the single source of truth:
40 rows of 80 chars ('1'..'9' and 'A' are the ten level biomes, '.' is deep
sea), the ten anchor tiles (`anchors`) and the derived `anchors_px` that the
game reads for landmark sprites, plates, routes and the camera. The constants
below (REGIONS, ISLETS, BRIDGES, COVES, ANCHORS_TILES) only seed a missing or
incomplete layout; once the JSON exists, _resolve() rebuilds water/ground,
decor and anchors_px from the edited grid + anchors, and _save_layout() writes
it back with one row per line. Re-run `python tools/generate-assets.py map`
after editing the grid or anchors.
"""
import json
import math
import os
import random

OUT_DIR = os.path.join("modules", "campaign", "art")
LAYOUT_PATH = os.path.join("modules", "campaign", "data", "world-map-layout.json")
TILE = 32
COLS, ROWS = 80, 40
ATLAS_COLS = 8
PROPS_COLS, PROPS_ROWS = 8, 3
LANDMARK, LANDMARK_COUNT = 64, 10
LAND_CHARS = "123456789A"
# Seed anchor tiles in campaign order: 1 Mossy Ruins .. 10 Desert Caravan.
ANCHORS_TILES = [(7, 24), (14, 17), (22, 25), (29, 15), (36, 8), (43, 24), (51, 16), (59, 9), (65, 27), (73, 17)]
# Biome land blobs (biome index, cx, cy, rx, ry) in tile coordinates.
REGIONS = [(0, 7, 24, 6.0, 4.3), (1, 14, 17, 5.6, 4.2), (2, 22, 25, 6.0, 4.4), (3, 29, 15, 5.6, 4.0), (4, 36, 8, 5.6, 3.8),
           (5, 43, 24, 5.6, 4.3), (6, 51, 16, 5.6, 4.0), (7, 59, 9, 5.6, 4.0), (8, 65, 27, 5.6, 4.3), (9, 73, 17, 5.0, 4.8)]
# Small decorative islands out at sea: (biome index, cx, cy, rx, ry).
ISLETS = [(3, 9, 6, 2.2, 1.4), (4, 22, 5, 2.0, 1.4), (7, 47, 4, 2.2, 1.5), (9, 70, 34, 2.4, 1.6), (5, 32, 33, 2.4, 1.5),
          (0, 52, 34, 2.2, 1.5), (2, 13, 35, 2.0, 1.3)]
# Land bridges between neighbouring regions: (from biome, to biome, waypoints).
BRIDGES = [(0, 1, [(9, 21), (12, 19)]), (1, 2, [(15, 20), (19, 23)]), (2, 3, [(24, 22), (27, 18)]), (3, 4, [(31, 13), (34, 10)]),
           (4, 5, [(38, 11), (39, 14), (40, 17), (41, 21)]), (5, 6, [(46, 21), (49, 18)]), (6, 7, [(54, 12), (57, 10)]),
           (7, 8, [(60, 12), (62, 16), (63, 20), (64, 23)]), (8, 9, [(69, 26), (71, 22), (72, 20)])]
# Bays carved out of the coast: (cx, cy, rx, ry) in tile coordinates.
COVES = [(38.5, 27.0, 2.4, 1.6), (12.0, 28.5, 2.0, 1.3), (56.5, 16.5, 1.6, 1.2)]
# Per biome: (base, dark, light, accent, shore, ground pattern).
BIOMES = [
    ((78, 134, 80), (56, 104, 68), (112, 168, 100), (214, 230, 150), (208, 190, 134), "tuft"),
    ((88, 78, 136), (64, 56, 108), (136, 122, 188), (156, 238, 250), (156, 142, 176), "glint"),
    ((92, 62, 58), (66, 42, 46), (134, 88, 72), (255, 150, 60), (76, 52, 48), "glint"),
    ((198, 222, 238), (162, 192, 218), (240, 250, 255), (150, 220, 255), (170, 204, 228), "glint"),
    ((216, 204, 178), (182, 168, 148), (246, 238, 212), (255, 210, 100), (238, 222, 190), "stone"),
    ((72, 120, 106), (48, 92, 88), (108, 162, 140), (255, 186, 128), (226, 210, 158), "ripple"),
    ((136, 108, 76), (102, 78, 56), (184, 150, 96), (255, 204, 110), (98, 92, 96), "rivet"),
    ((150, 100, 56), (112, 70, 42), (204, 142, 66), (255, 196, 104), (200, 170, 108), "tuft"),
    ((52, 54, 88), (38, 40, 68), (86, 92, 140), (255, 96, 200), (112, 116, 140), "neon"),
    ((216, 184, 118), (182, 148, 86), (244, 214, 150), (92, 200, 196), (238, 208, 142), "ripple"),
]


def _default_grid():
    """Paints the default ASCII biome grid from regions, islets, bridges, coves."""
    g = [["."] * COLS for _ in range(ROWS)]

    def blob(ch, cx, cy, rx, ry, keep=False):
        for y in range(max(0, int(cy - ry - 1)), min(ROWS, int(cy + ry + 2))):
            for x in range(max(0, int(cx - rx - 1)), min(COLS, int(cx + rx + 2))):
                dx, dy = (x - cx) / rx, (y - cy) / ry
                if dx * dx + dy * dy <= 1.0 + 0.05 * math.sin(x * 0.8 + y * 0.5 + cx) + 0.03 * math.sin(y * 1.1 - x * 0.4):
                    if keep or g[y][x] == ".":
                        g[y][x] = ch

    for b, cx, cy, rx, ry in REGIONS:
        blob("*", cx, cy, rx, ry)
    for y in range(ROWS):
        for x in range(COLS):
            if g[y][x] == "*":
                b = min(range(len(REGIONS)), key=lambda i: ((x - REGIONS[i][1]) / REGIONS[i][3]) ** 2 + ((y - REGIONS[i][2]) / REGIONS[i][4]) ** 2)
                g[y][x] = LAND_CHARS[b]
    for b, cx, cy, rx, ry in ISLETS:
        blob(LAND_CHARS[b], cx, cy, rx, ry, keep=True)
    for b0, b1, pts in BRIDGES:
        seg = [math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1]) for i in range(len(pts) - 1)]
        total, walked = max(sum(seg), 0.001), 0.0
        for i in range(len(pts) - 1):
            steps = int(max(abs(pts[i + 1][0] - pts[i][0]), abs(pts[i + 1][1] - pts[i][1])) * 2) + 1
            for k in range(steps + 1):
                t = k / float(steps)
                ch = LAND_CHARS[b0 if (walked + seg[i] * t) / total < 0.5 else b1]
                cx, cy = pts[i][0] + (pts[i + 1][0] - pts[i][0]) * t, pts[i][1] + (pts[i + 1][1] - pts[i][1]) * t
                for oy in (-0.5, 0.5):
                    for ox in (-0.5, 0.5):
                        x, y = int(round(cx + ox)), int(round(cy + oy))
                        if 0 <= x < COLS and 0 <= y < ROWS and g[y][x] == ".":
                            g[y][x] = ch
            walked += seg[i]
    for cx, cy, rx, ry in COVES:
        for y in range(max(0, int(cy - ry - 1)), min(ROWS, int(cy + ry + 2))):
            for x in range(max(0, int(cx - rx - 1)), min(COLS, int(cx + rx + 2))):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    g[y][x] = "."
    for y in range(ROWS):
        for x in range(COLS):
            if x < 2 or x >= COLS - 2 or y < 2 or y >= ROWS - 2:
                g[y][x] = "."
    for b, (tx, ty) in enumerate(ANCHORS_TILES):
        for oy in range(-2, 3):
            for ox in range(-2, 3):
                if 0 <= tx + ox < COLS and 0 <= ty + oy < ROWS and (abs(ox) <= 1 or abs(oy) <= 1):
                    g[ty + oy][tx + ox] = LAND_CHARS[b]
    return ["".join(row) for row in g]


def _load_layout(root):
    """Reads the editable grid/anchors from the JSON layout when present."""
    path = os.path.join(root, LAYOUT_PATH)
    data = {}
    if os.path.isfile(path):
        try:
            with open(path, "r", encoding="utf-8") as handle:
                loaded = json.load(handle)
            data = loaded if isinstance(loaded, dict) else {}
        except (ValueError, OSError):
            data = {}
    grid = data.get("grid")
    if not isinstance(grid, list) or len(grid) != ROWS or any(not isinstance(r, str) or len(r) != COLS for r in grid):
        data["grid"] = _default_grid()
    anchors = data.get("anchors")
    data["anchors"] = anchors if isinstance(anchors, list) and len(anchors) == len(ANCHORS_TILES) else [list(a) for a in ANCHORS_TILES]
    return data, path

def _resolve(data):
    """Turns the ASCII grid into water, ground and decor layer arrays."""
    grid = data["grid"]
    anchors = [(int(a[0]), int(a[1])) for a in data["anchors"]]

    def land(x, y):
        return 0 <= x < COLS and 0 <= y < ROWS and grid[y][x] in LAND_CHARS

    ground, water = [[-1] * COLS for _ in range(ROWS)], [[-1] * COLS for _ in range(ROWS)]
    for y in range(ROWS):
        for x in range(COLS):
            h, b = (x * 7349 ^ y * 9151) & 255, LAND_CHARS.find(grid[y][x]) if land(x, y) else -1
            if b >= 0:
                ground[y][x] = b * 4 + (3 if any(not land(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) else h % 3)
            elif any(land(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                water[y][x] = 45 + (h & 1)
            elif any(land(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                water[y][x] = 43 + (h & 1)
            else:
                near = any(grid[yy][xx] in LAND_CHARS for yy in range(max(0, y - 4), min(ROWS, y + 5)) for xx in range(max(0, x - 4), min(COLS, x + 5)))
                water[y][x] = 40 + h % 3 if near else 47
    rng, decor = random.Random(4217), []
    for y in range(1, ROWS - 1):
        for x in range(1, COLS - 1):
            b = LAND_CHARS.find(grid[y][x])
            if b < 0 or ground[y][x] % 4 == 3 or not all(land(x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                continue
            if any(abs(x - ax) <= 1 and abs(y - ay) <= 1 for ax, ay in anchors):
                continue
            if rng.random() <= 0.18:
                decor.append([x, y, b * 2 + rng.randrange(2)])
    data.update({"tile_size": TILE, "cols": COLS, "rows": ROWS, "atlas_cols": ATLAS_COLS, "props_cols": PROPS_COLS,
                 "props_rows": PROPS_ROWS, "landmark_size": LANDMARK, "decor": decor, "ground": ground, "water": water,
                 "anchors_px": [[tx * TILE + TILE // 2, ty * TILE + TILE // 2] for tx, ty in anchors]})
    return data

def _save_layout(path, data):
    """Writes the layout JSON with one grid/layer row per line (easy to edit)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    parts = ["{"]
    for key in ("tile_size", "cols", "rows", "atlas_cols", "props_cols", "props_rows", "landmark_size"):
        parts.append('  "%s": %d,' % (key, data[key]))
    rows_of = lambda key: ["    [%s]%s" % (",".join(str(v) for v in row), "," if i < len(data[key]) - 1 else "")
                           for i, row in enumerate(data[key])]
    parts.append('  "grid": [\n%s\n  ],' % ",\n".join('    "%s"' % row for row in data["grid"]))
    parts.append('  "anchors": %s,' % json.dumps(data["anchors"]))
    parts.append('  "anchors_px": %s,' % json.dumps(data["anchors_px"]))
    parts.append('  "water": [\n%s\n  ],' % "\n".join(rows_of("water")))
    parts.append('  "ground": [\n%s\n  ],' % "\n".join(rows_of("ground")))
    entries = data["decor"]
    parts.append('  "decor": [\n%s\n  ]' % ",\n".join("    " + ", ".join(json.dumps(e) for e in entries[i:i + 6]) for i in range(0, len(entries), 6)))
    parts.append("}")
    text = "\n".join(parts) + "\n"
    if os.path.isfile(path):
        with open(path, "r", encoding="utf-8") as handle:
            if handle.read() == text:
                return False
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    return True
