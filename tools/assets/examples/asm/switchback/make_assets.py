#!/usr/bin/env python3
"""Makes the world of Switchback (HD/examples/asm/switchback), a road up a mountain and down again:

    python3 tools/assets/examples/asm/switchback/make_assets.py [a folder for a map of it, to look at]

  height.bin    64 x 64 words: how high the land is at each corner of the tiles
  tiles.bin     64 x 64 longs: a tile's two halves' colours, how it is cut in two and in which of its quarters a tree
                stands (a bit each: south-west, south-east, north-west, north-east)
  road.bin      the road: how many places (a long) and which way it sets out (a word, 65536 once round, and a word of
                nothing), then for each place its middle (x, y: longs, z: a word), which way is to its left (x, y:
                words, 16384 long), how fast it can be taken there (a byte) and what is painted there (a byte: 1 a
                dash in the middle from here half way to the next, 2 the lighter of the way's two greys, 4 the line the
                cars start at, across the way from the place before to here); and after them, for
                every sixteen places (and the one after them), the part of the world they are in: the least x and y
                and the most, longs
  colours.bin   the palette: 256 longs
  map.bin       the little map of the road, north up: how wide and high it is (words, pixels), how many of the world's
                units a pixel of it is (a word) and a word of nothing, the x of its left edge and the y of its top
                edge in the world (longs), then its picture, a byte a pixel: 0 nothing, 1 the road's dark edge, 2 the
                road and the line the cars start at across it
  car.n68m      the car: an object of Solid's, to be opened and changed there. Its nose is at the far end

x is to the east and y to the north, a tile is 2048 each way. The road is laid first, from a few places it goes through; the
land is made to meet it, four times as finely as the game has it, and mountains rise and valleys fall where it is not."""
import math
import os
import random
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "models"))
import make_models  # noqa: E402
from make_models import Part, write_n68m  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", "..", "HD", "examples", "asm", "switchback"))
make_models.OUT = OUT
N = 256                                         # the land is made this many corners each way, so far apart, …
TILE = 512
GAME = 4                                        # … and the game has every fourth of them
STEP = 768                                      # from one place of the road to the next (the program's ROAD_STEP)
HALF = 900                                      # the road's half width
MAP = 52                                        # the little map: the road is so many pixels the longer way, …
MAP_EDGE = 4                                    # … with so many round it
HIGH = 1.45                                     # everything this much higher than it is written below
WATER = 380

# The road: x, y (tiles) and how high. Round against the clock: east along the valley, up the mountain's side in four
# legs, over the pass, along the ridge and down the west side in long bends.
WAY = [
    (52, 42, 600), (84, 40, 600), (118, 42, 620), (150, 42, 660),
    (174, 48, 800), (188, 64, 1100), (184, 82, 1500),
    (160, 90, 2000), (132, 92, 2500), (112, 96, 2950),
    (101, 104, 3250), (104, 114, 3500), (120, 116, 3850),
    (146, 114, 4350), (172, 116, 4850), (190, 122, 5250),
    (198, 132, 5550), (192, 142, 5850), (174, 144, 6250),
    (150, 142, 6750), (130, 146, 7200), (119, 154, 7500),
    (121, 164, 7750), (136, 168, 8100), (158, 170, 8600),
    (180, 178, 9150), (190, 194, 9650), (180, 210, 10050),
    (160, 216, 10350), (140, 214, 10150), (122, 208, 10300), (102, 210, 10000), (82, 214, 10200), (62, 210, 9900),
    (46, 198, 9300), (40, 180, 8500), (50, 162, 7600), (58, 146, 6800),
    (46, 130, 5900), (42, 114, 5000), (56, 100, 4100), (60, 86, 3300),
    (44, 74, 2400), (34, 60, 1500), (38, 48, 800),
]

GRIP = 3.8                                      # what the tyres hold: so much can a car's way turn a frame, a frame,
TURN = 480 / 65536 * 2 * math.pi                # and never more than this (the game's HOLD and TURN are these)
CRESTS = [(0.691, 260), (0.737, 300)]           # how far round the road each is, and how much higher than the road was

LIGHT = (-0.56, 0.54, 0.63)                      # from the north-west, not very high
MIST = (198, 210, 222)
SHADES = [
    ("grass", [(30, 70, 44), (40, 88, 48), (52, 106, 52), (66, 124, 56), (84, 142, 60), (106, 160, 66), (132, 176, 76), (160, 192, 92)]),
    ("heath", [(70, 72, 50), (92, 92, 56), (116, 112, 62), (142, 132, 70), (168, 152, 82), (192, 172, 98)]),
    ("rock", [(74, 72, 86), (88, 86, 96), (102, 98, 106), (118, 112, 116), (134, 126, 126), (152, 142, 138), (172, 162, 154), (196, 186, 176)]),
    ("snow", [(120, 136, 180), (152, 166, 204), (184, 196, 224), (212, 220, 238), (234, 238, 246), (252, 252, 252)]),
    ("gravel", [(112, 100, 84), (136, 122, 100), (160, 144, 118), (182, 166, 138)]),
    ("water", [(38, 84, 128), (48, 104, 148), (62, 124, 166), (84, 146, 182)]),
]
FIRST = 8
AT, COLOURS = {}, []
for name, colours in SHADES:
    AT[name] = (FIRST + len(COLOURS), len(colours))
    COLOURS += colours
TREES = FIRST + len(COLOURS)                     # four colours for them
CAR = 64                                        # the car's colours from here on, …
CAR_COLOURS = 96                                # … so many


def save(name, data):
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(data)
    print(f"{name}: {len(data)} bytes")


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def noise(seed, cells):
    """Smooth noise between −1 and 1, with so many cells across the map."""
    r = random.Random(seed)
    grid = [[r.uniform(-1, 1) for _ in range(cells + 1)] for _ in range(cells + 1)]

    def at(x, y):
        fx, fy = x * cells / N, y * cells / N
        ix, iy = min(cells - 1, int(fx)), min(cells - 1, int(fy))
        tx, ty = smooth(fx - ix), smooth(fy - iy)
        a = grid[iy][ix] + (grid[iy][ix + 1] - grid[iy][ix]) * tx
        b = grid[iy + 1][ix] + (grid[iy + 1][ix + 1] - grid[iy + 1][ix]) * tx
        return a + (b - a) * ty
    return at


# ── The road ─────────────────────────────────────────────────────────────────────

def make_road():
    pts = [(x * TILE, y * TILE, z * HIGH) for x, y, z in WAY]
    n, fine = len(pts), []
    for i in range(n):                                                  # a curve through them all
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for k in range(48):
            t = k / 48
            fine.append(tuple(0.5 * (2 * p1[c] + (p2[c] - p0[c]) * t + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * t * t
                                     + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * t * t * t) for c in range(3)))
    along = [0.0]
    for i in range(len(fine)):
        a, b = fine[i], fine[(i + 1) % len(fine)]
        along.append(along[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    length = along[-1]
    count = int(round(length / STEP / 16)) * 16                           # (whole sixteens)
    mid, j = [], 0
    for k in range(count):                                              # places as far from each other all the way
        s = k * length / count
        while along[j + 1] < s:
            j += 1
        t = (s - along[j]) / (along[j + 1] - along[j])
        a, b = fine[j], fine[(j + 1) % len(fine)]
        mid.append([a[c] + (b[c] - a[c]) * t for c in range(3)])
    for _ in range(3):                                                  # (its height without sudden changes)
        mid = [[m[0], m[1], (mid[i - 1][2] + 2 * m[2] + mid[(i + 1) % count][2]) / 4] for i, m in enumerate(mid)]
    for at, high in CRESTS:                                             # and the crests a car leaves the ground at
        c = int(round(at * count))
        for k in range(-4, 5):
            mid[(c + k) % count][2] += high * (1 - abs(k) / 4)
    road = []
    for i, m in enumerate(mid):
        a, b = mid[i - 1], mid[(i + 1) % count]
        tx, ty = b[0] - a[0], b[1] - a[1]
        size = math.hypot(tx, ty)
        tx, ty = tx / size, ty / size
        road.append({"x": m[0], "y": m[1], "z": m[2], "tx": tx, "ty": ty, "nx": -ty, "ny": tx})
    step = length / count
    for i, r in enumerate(road):                                        # how tight the bend is: the radius of its circle
        a, b = road[i - 1], road[(i + 1) % count]
        turn = math.atan2(a["tx"] * b["ty"] - a["ty"] * b["tx"], a["tx"] * b["tx"] + a["ty"] * b["ty"])
        r["radius"] = 2 * step / max(1e-6, abs(turn))
        r["limit"] = min(185.0, 0.84 * math.sqrt(GRIP * r["radius"]), 0.84 * TURN * r["radius"])
    for _ in range(2):                                                  # … and slow enough before it to brake in time
        for i in range(count - 1, -1, -1):
            nxt = road[(i + 1) % count]["limit"]
            road[i]["limit"] = min(road[i]["limit"], math.sqrt(nxt * nxt + 2 * 0.55 * step))
    print(f"the road: {count} places, {length / TILE:.0f} tiles round, from {min(r['z'] for r in road):.0f} to "
          f"{max(r['z'] for r in road):.0f} high, the tightest bend {min(r['radius'] for r in road):.0f}, "
          f"the steepest {max(abs(road[i]['z'] - road[i - 1]['z']) / step for i in range(count)) * 100:.0f} %")
    return road, step


# ── The land ─────────────────────────────────────────────────────────────────────

def make_land(road, step):
    count = len(road)
    near = [[(1e9, 0.0, 0)] * N for _ in range(N)]                      # for each corner: how far from the road, how high
    reach = 29                                                          #   the road is there, and which place
    for k, r in enumerate(road):
        b = road[(k + 1) % count]
        cx, cy = int(r["x"] // TILE), int(r["y"] // TILE)
        for j in range(max(0, cy - reach), min(N, cy + reach + 1)):
            for i in range(max(0, cx - reach), min(N, cx + reach + 1)):
                px, py = i * TILE - r["x"], j * TILE - r["y"]
                t = max(0.0, min(1.0, (px * (b["x"] - r["x"]) + py * (b["y"] - r["y"])) / (step * step)))
                d = math.hypot(px - t * (b["x"] - r["x"]), py - t * (b["y"] - r["y"]))
                if d < near[j][i][0] and d < reach * TILE:
                    near[j][i] = (d, r["z"] + (b["z"] - r["z"]) * t, k)
    base = [[near[j][i][1] if near[j][i][0] < 1e8 else None for i in range(N)] for j in range(N)]
    todo = [(i, j) for j in range(N) for i in range(N) if base[j][i] is not None]
    while todo:                                                         # further away: as the nearest that has one
        more = []
        for i, j in todo:
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                x, y = i + di, j + dj
                if 0 <= x < N and 0 <= y < N and base[y][x] is None:
                    base[y][x] = base[j][i]
                    more.append((x, y))
        todo = more
    for _ in range(3):                                                  # … and all of it smoothed: the mountain's sides
        for turn in range(2):
            out = [[0.0] * N for _ in range(N)]
            for j in range(N):
                for i in range(N):
                    total, n = 0.0, 0
                    for k in range(-6, 7):
                        x, y = (i + k, j) if turn == 0 else (i, j + k)
                        if 0 <= x < N and 0 <= y < N:
                            total += base[y][x]
                            n += 1
                    out[j][i] = total / n
            base = out
    ridge, low, mid, fine = noise(21, 10), noise(5, 5), noise(12, 20), noise(3, 52)
    h = [[0] * N for _ in range(N)]
    for j in range(N):
        for i in range(N):
            d, z, _ = near[j][i]
            away = smooth((d - 5 * TILE) / (23 * TILE))                  # mountains and valleys where the road is not:
            up = 1 - abs(ridge(i, j))                                   #   between two of its legs there is only the side
            wild = base[j][i] + away * (6400 * up * up + 4200 * low(i, j) - 1700) + (90 + 200 * away) * fine(i, j)
            wild += smooth((d - 2 * TILE) / (6 * TILE)) * 520 * mid(i, j)
            t = smooth((d - (HALF + 260)) / (5.5 * TILE))
            v = z + (wild - z) * t if d < 1e8 else wild
            h[j][i] = int(max(WATER, min(32000, v)))
    return h, near


def corners(h, x, y):
    return h[y][x], h[y][x + 1], h[y + 1][x + 1], h[y + 1][x]


def coarser(h, near):
    """Every second corner: the land as the game has it."""
    n = N // GAME
    return [[h[j * GAME][i * GAME] for i in range(n)] for j in range(n)], [[near[j * GAME][i * GAME] for i in range(n)] for j in range(n)]


def shade(name, light):
    first, n = AT[name]
    return first + max(0, min(n - 1, int(light * n)))


def make_tiles(h, near, fine):
    r = random.Random(68)
    fine_patch, fine_woods = noise(41, 30), noise(77, 14)
    patch, woods = (lambda x, y: fine_patch(x * GAME, y * GAME)), (lambda x, y: fine_woods(x * GAME, y * GAME))
    n, TILE = N // GAME, globals()["TILE"] * GAME
    tiles = [[0] * n for _ in range(n)]
    place = [(0, 0), (1, 0), (1, 1), (0, 1)]
    for y in range(n - 1):
        for x in range(n - 1):
            c = corners(h, x, y)
            split = 0 if abs(c[0] - c[2]) <= abs(c[1] - c[3]) else 1    # along the flatter of the two
            halves = [(0, 1, 2), (0, 2, 3)] if split == 0 else [(1, 2, 3), (1, 3, 0)]
            d = min(near[y][x][0], near[y][x + 1][0], near[y + 1][x][0], near[y + 1][x + 1][0])
            inks, steep = [], 0
            for t in halves:
                p = [(place[i][0] * TILE, place[i][1] * TILE, c[i]) for i in t]
                u, v = [p[1][i] - p[0][i] for i in range(3)], [p[2][i] - p[0][i] for i in range(3)]
                m = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                size = math.sqrt(sum(a * a for a in m))
                m = [a / size for a in m]
                slope = 1 - m[2]
                steep = max(steep, slope)
                high = sum(q[2] for q in p) / 3 / HIGH + 700 * patch(x, y) + r.uniform(-250, 250)
                light = 0.52 + 1.15 * (sum(a * b for a, b in zip(m, LIGHT)) - LIGHT[2]) + r.uniform(-0.05, 0.05) + 0.08 * patch(x, y)
                if max(c) <= WATER:
                    kind, light = "water", 0.5 + 0.5 * patch(x, y) + r.uniform(-0.12, 0.12)
                elif high > 11200 and slope < 0.2:
                    kind = "snow"
                elif slope > 0.16 or high > 9900:
                    kind = "rock"
                elif high > 5600:
                    kind = "heath"
                else:
                    kind = "grass"
                inks.append((kind, shade(kind, light)))
            thing = 0
            if steep < 0.1 and inks[0][0] in ("grass", "heath") and inks[1][0] in ("grass", "heath"):
                for q in range(4):                                      # a tree in each quarter that is in the woods and
                    qx, qy = x * GAME + (q & 1) * 2 + 1, y * GAME + (q >> 1) * 2 + 1    # not too near the road
                    qd = min(fine[qy + v][qx + u][0] for u in (-1, 0, 1) for v in (-1, 0, 1))
                    w = fine_woods(qx, qy) + r.uniform(-0.3, 0.3) - (0.3 if inks[0][0] == "heath" else 0)
                    if qd > HALF + 1300 and w > 0.2:
                        thing |= 1 << q
            tiles[y][x] = inks[0][1] << 24 | inks[1][1] << 16 | split << 8 | thing
    return tiles


# ── The colours ──────────────────────────────────────────────────────────────────

def longs(colours):
    return b"".join(struct.pack(">I", 0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]) for c in colours)


def make_colours():
    first = [MIST, (26, 30, 40), (244, 244, 236), (74, 76, 86), (80, 82, 92), (236, 200, 72), (200, 60, 52), (0, 0, 0)]
    trees = [(22, 60, 44), (34, 84, 52), (54, 110, 60), (74, 50, 44)]
    palette = first + COLOURS + trees
    palette += [(0, 0, 0)] * (256 - len(palette))
    save("colours.bin", longs(palette))
    return palette


# ── The car ──────────────────────────────────────────────────────────────────────

def make_car():
    RED, DEEP, GLASS, TYRE, LAMP, REAR, GREY = range(7)
    colours = [0xE8402C, 0xA82A24, 0x2C3C58, 0x24242C, 0xFFF0B0, 0xFF5040, 0x8C909C]

    def slab(name, sections, colour):
        p = Part(name)
        p.loft(sections, colour)
        return p

    def rect(y, x, z0, z1):
        return [(-x, y, z0), (x, y, z0), (x, y, z1), (-x, y, z1)]

    body = slab("Body", [rect(-4.5, 1.9, 0.75, 1.75), rect(-4.1, 2.1, 0.6, 1.9), rect(3.2, 2.1, 0.6, 1.8), rect(4.5, 1.8, 0.7, 1.35)],
                lambda s, i: DEEP if i in (1, 3) else GREY if i == 0 else RED)
    roof = slab("Cabin", [rect(-3.1, 1.75, 1.85, 2.0), rect(-2.3, 1.6, 1.85, 2.85), rect(0.3, 1.6, 1.85, 2.85), rect(1.7, 1.75, 1.8, 1.9)],
                lambda s, i: RED if i == 2 and s == 1 else GLASS)
    wheels = Part("Wheels")
    for x in (-1, 1):
        for y in (-2.9, 2.7):
            wheels.box(x * 2.3 - 0.45, y - 0.75, 0.0, x * 2.3 + 0.45, y + 0.75, 1.5, TYRE)
    lamps = Part("Lamps")
    for x in (-1.2, 1.2):
        lamps.face([(x - 0.45, 4.52, 0.85), (x + 0.45, 4.52, 0.85), (x + 0.45, 4.52, 1.25), (x - 0.45, 4.52, 1.25)][::-1], LAMP)
        lamps.face([(x - 0.5, -4.52, 1.05), (x + 0.5, -4.52, 1.05), (x + 0.5, -4.52, 1.55), (x - 0.5, -4.52, 1.55)], REAR)
    write_n68m("car.n68m", colours, [body, roof, wheels, lamps])


# ── A map to look at ─────────────────────────────────────────────────────────────

def png(path, w, h, rgb):
    raw = b"".join(b"\0" + bytes(rgb[y * w * 3:(y + 1) * w * 3]) for y in range(h))
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def make_map(folder, h, tiles, road, palette):
    size, n, TILE = 6, N // GAME, globals()["TILE"] * GAME
    w = n * size
    rgb = bytearray(w * w * 3)
    for y in range(n - 1):
        for x in range(n - 1):
            t = tiles[y][x]
            for v in range(size):
                for u in range(size):
                    first = (u > v) if not (t >> 8 & 1) else (u + v >= size)
                    c = palette[t >> 24 if first else t >> 16 & 255]
                    if t & 255 and u == 1 and v == 1:
                        c = (20, 60, 40)
                    at = ((n - 1 - y) * size + (size - 1 - v)) * w * 3 + (x * size + u) * 3
                    rgb[at:at + 3] = bytes(c)
    for k, r in enumerate(road):
        for off in range(-HALF, HALF + 1, 120):
            x, y = (r["x"] + r["nx"] * off) * size / TILE, (r["y"] + r["ny"] * off) * size / TILE
            at = (int(n * size - 1 - y) * w + int(x)) * 3
            rgb[at:at + 3] = bytes((70, 72, 84) if r["limit"] > 80 else (150, 80, 60))
    png(os.path.join(folder, "switchback-map.png"), w, w, rgb)


def make_minimap(road):
    """The road from above in MAP pixels the longer way, a pixel wide with a dark edge, the start line across it."""
    least_x, most_x = min(r["x"] for r in road), max(r["x"] for r in road)
    least_y, most_y = min(r["y"] for r in road), max(r["y"] for r in road)
    unit = int(math.ceil(max(most_x - least_x, most_y - least_y) / MAP))
    left, top = int(least_x) - MAP_EDGE * unit, int(most_y) + MAP_EDGE * unit
    w = (int(most_x) - left) // unit + 1 + MAP_EDGE
    h = (top - int(least_y)) // unit + 1 + MAP_EDGE
    way = set()
    for k, r in enumerate(road):
        nxt = road[(k + 1) % len(road)]
        for part in range(4):                   # (the places are nearer each other than the pixels are, but not by much)
            x = r["x"] + (nxt["x"] - r["x"]) * part / 4
            y = r["y"] + (nxt["y"] - r["y"]) * part / 4
            way.add(((int(x) - left) // unit, (top - int(y)) // unit))
    line = set()
    r = road[1]
    for off in (-1.5, -0.5, 0.5, 1.5):          # the start line: four pixels across the road
        x, y = r["x"] + r["nx"] * off * unit, r["y"] + r["ny"] * off * unit
        line.add(((int(x) - left) // unit, (top - int(y)) // unit))
    picture = bytearray(w * h)
    for x, y in way | line:
        for v in (-1, 0, 1):
            for u in (-1, 0, 1):
                picture[(y + v) * w + x + u] = 1
    for x, y in way | line:
        picture[y * w + x] = 2
    return struct.pack(">4H2l", w, h, unit, 0, left, top) + bytes(picture), (w, h, unit, left, top, picture)


def main():
    os.makedirs(OUT, exist_ok=True)
    road, step = make_road()
    h, near = make_land(road, step)
    fine = near
    h, near = coarser(h, near)
    tiles = make_tiles(h, near, fine)
    palette = make_colours()
    save("height.bin", b"".join(struct.pack(">%dh" % len(row), *row) for row in h))
    save("tiles.bin", b"".join(struct.pack(">%dI" % len(row), *row) for row in tiles))
    out = struct.pack(">IHH", len(road), int(round(math.atan2(-road[0]["tx"], road[0]["ty"]) * 32768 / math.pi)) & 0xFFFF, len(road) // 16)
    for k, r in enumerate(road):
        paint = 1 | (2 if k % 4 < 2 else 0) | (4 if k == 1 else 0)
        out += struct.pack(">2l3h2B", int(round(r["x"])), int(round(r["y"])), int(round(r["z"])), int(round(r["nx"] * 16384)),
                           int(round(r["ny"] * 16384)), int(r["limit"]), paint)
    for k in range(0, len(road), 16):
        some = [road[(k + i) % len(road)] for i in range(17)]
        out += struct.pack(">4l", int(min(r["x"] for r in some)), int(min(r["y"] for r in some)),
                           int(max(r["x"] for r in some)) + 1, int(max(r["y"] for r in some)) + 1)
    save("road.bin", out)
    little, (wide, high, unit, left, top, picture) = make_minimap(road)
    save("map.bin", little)
    make_car()
    if len(sys.argv) > 1:
        make_map(sys.argv[1], h, tiles, road, palette)
    if len(sys.argv) > 1:                       # (the little map, eight times as large, to look at)
        inks = {0: (60, 110, 60), 1: (24, 24, 32), 2: (240, 240, 240)}
        big = bytearray()
        for y in range(high * 8):
            for x in range(wide * 8):
                big += bytes(inks[picture[(y // 8) * wide + x // 8]])
        png(os.path.join(sys.argv[1], "switchback-little-map.png"), wide * 8, high * 8, big)
    print("the little map:", wide, "x", high, "pixels of", unit, "units")
    print("high:", max(max(row) for row in h), "trees:", sum(bin(t & 15).count("1") for row in tiles for t in row))


main()
