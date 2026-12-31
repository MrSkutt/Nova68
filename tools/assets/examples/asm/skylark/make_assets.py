#!/usr/bin/env python3
"""Makes the world of Skylark (HD/examples/asm/skylark):

    python3 tools/assets/examples/asm/skylark/make_assets.py

  height.bin    128 x 128 words: how high the land is at each corner of the tiles; 0 is the sea. It goes round:
                what is off one side is on the other
  tiles.bin     128 x 128 longs: a tile's two halves' shades, how it is cut in two and what stands on it
  colours.bin   the palette: 256 longs
  days.bin      for each time of the day, in fine weather and in grey: the palette's first 176 colours, the sky's from the
                horizon up, the sea's from near to far (256 each) and what the ship's are multiplied by
  villages.bin  the villages' squares: x, y and how high they are
  stars.bin     the stars: which way, and how many pixels above the horizon
  title.bin     the game's name: seven letters of 64 x 64
  stamp.bin     a postcard's stamp, 40 x 44
  dark.bin      what each colour is in the shadow
  course.bin    the rings: x, y, z and the way they are flown through
  biplane.n68m  the biplane and
  skylark.n68m  the jet: objects of Solid's, to be opened and changed there. A part named Propeller turns in the game

x is to the east and y to the north. The light comes from where the sun is: north-west, low."""
import math
import os
import random
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "models"))
from make_models import Part, write_n68m  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", "..", "HD", "examples", "asm", "skylark"))
N = 128
TILE = 16384
TOP = 32000                                     # the highest mountain
LEVELS = 6                                      # how far away: the first as it is, the last almost the haze
FIRST = 8                                       # the land's first colour
OBJECTS = 176                                   # the ship's: 64 of them, then some that are the same all day, and the rings'

SUN = math.radians(48)                          # how far round to the left of north
LIGHT = (-math.sin(SUN) * 0.86, math.cos(SUN) * 0.86, 0.51)

HAZE = (244, 196, 160)
# the shades: a name, and its colours from dark to light
SHADES = [
    ("sand", [(178, 140, 106), (214, 178, 132), (240, 212, 164)]),
    ("grass", [(34, 62, 62), (44, 82, 64), (60, 104, 66), (82, 128, 68), (110, 152, 72), (144, 176, 80), (184, 198, 96)]),
    ("heath", [(74, 58, 78), (108, 80, 86), (146, 106, 90), (188, 140, 98)]),
    ("rock", [(66, 60, 84), (98, 88, 108), (138, 122, 130), (186, 164, 156)]),
    ("snow", [(136, 146, 188), (196, 196, 218), (252, 238, 222)]),
    ("pine", [(20, 50, 56), (48, 94, 66)]),
    ("wood", [(70, 46, 48)]),
    ("wall", [(150, 130, 144), (250, 232, 206)]),
    ("roof", [(122, 44, 56), (206, 84, 66)]),
]
AT, COLOURS = {}, []
for name, colours in SHADES:
    AT[name] = (len(COLOURS), len(colours))
    COLOURS += colours
assert len(COLOURS) == (OBJECTS - FIRST) // LEVELS, len(COLOURS)


def shade(name, light):
    first, n = AT[name]
    return first + max(0, min(n - 1, int(light * n)))


def mix(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def save(name, data):
    with open(os.path.join(OUT, name), "wb") as f:
        f.write(data)
    print(f"{name}: {len(data)} bytes")


# ── The land ─────────────────────────────────────────────────────────────────────

def noise(seed, cells):
    """Smooth noise over the whole map that goes round, from -1 to 1."""
    r = random.Random(seed)
    g = [[(math.cos(a), math.sin(a)) for a in (r.random() * 2 * math.pi for _ in range(cells))] for _ in range(cells)]

    def at(x, y):
        x, y = x / N * cells, y / N * cells
        i, j = math.floor(x), math.floor(y)
        u, v = x - i, y - j
        def corner(a, b):
            gx, gy = g[(j + b) % cells][(i + a) % cells]
            return gx * (u - a) + gy * (v - b)
        s, t = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10)
        a = corner(0, 0) + (corner(1, 0) - corner(0, 0)) * s
        b = corner(0, 1) + (corner(1, 1) - corner(0, 1)) * s
        return (a + (b - a) * t) * 1.5
    return at


def make_land():
    big, mid, small, fine, ridge = noise(5, 4), noise(12, 8), noise(3, 16), noise(9, 34), noise(21, 9)
    h = [[0.0] * N for _ in range(N)]
    for y in range(N):
        for x in range(N):
            v = 0.62 * big(x, y) + 0.42 * mid(x, y) + 0.17 * small(x, y) + 0.06 * fine(x, y) + 0.02
            if v <= 0:
                continue
            up = 1 - abs(ridge(x, y))                                   # crests where that noise is 0
            v = v * 0.55 + v * v * 1.5 * up * up
            h[y][x] = min(1.0, v) * TOP * 1.35
    top = max(max(row) for row in h)
    for y in range(N):
        for x in range(N):
            v = h[y][x] * TOP / top
            h[y][x] = 0 if v < 260 else int(v)
    return h


def corners(h, x, y):
    return h[y][x], h[y][(x + 1) % N], h[(y + 1) % N][(x + 1) % N], h[(y + 1) % N][x]


def make_tiles(h):
    r = random.Random(68)
    woods, meadow = noise(77, 11), noise(41, 26)
    villages, squares = find_villages(h, r)
    tiles = [[0] * N for _ in range(N)]
    for y in range(N):
        for x in range(N):
            c = corners(h, x, y)
            if not any(c):
                if r.random() < 0.20:
                    tiles[y][x] = 35                                    # a glimpse of the sun on a wave
                continue
            split = 0 if abs(c[0] - c[2]) <= abs(c[1] - c[3]) else 1    # along the flatter of the two
            halves = [(0, 1, 2), (0, 2, 3)] if split == 0 else [(1, 2, 3), (1, 3, 0)]
            place = [(0, 0), (1, 0), (1, 1), (0, 1)]
            inks, steep = [], 0
            for t in halves:
                p = [(place[i][0] * TILE, place[i][1] * TILE, c[i]) for i in t]
                u, v = [p[1][i] - p[0][i] for i in range(3)], [p[2][i] - p[0][i] for i in range(3)]
                n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                size = math.sqrt(sum(a * a for a in n))
                n = [a / size for a in n]
                steep = max(steep, 1 - n[2])
                high = sum(q[2] for q in p) / 3 + r.uniform(-900, 900)
                light = 0.5 + 1.35 * (sum(a * b for a, b in zip(n, LIGHT)) - LIGHT[2])
                light += r.uniform(-0.06, 0.06) + 0.16 * meadow(x, y)
                slope = 1 - n[2]
                kind = ("snow" if high > 23500 and slope < 0.42 else "rock" if slope > 0.30 or high > 20500
                        else "heath" if high > 12500 else "sand" if high < 750 else "grass")
                inks.append(shade(kind, light))
            thing, low, high = 0, min(c), max(c)
            if (x, y) in villages:
                thing = villages[(x, y)]
            elif low > 500 and high < 15000 and steep < 0.24:
                w = woods(x, y) + r.uniform(-0.25, 0.25)
                if w > 0.16:
                    thing = r.choice([7, 11, 13, 5, 10, 3, 6, 9, 12])
                elif w > -0.05:
                    thing = r.choice([0, 0, 0, 1, 2, 4, 8, 5])
                away = min(math.hypot(min(abs(x - a), N - abs(x - a)), min(abs(y - b), N - abs(y - b))) for a, b in squares)
                if away < 7:                                            # round a village there are fields, and few trees
                    thing &= (1, 0, 4, 0, 8, 2, 0)[(x * 5 + y * 3) % 7] if away < 5 else 5
                elif math.hypot(x - 44, y - 97) < 9:                    # and there is a way through the thickest wood, by a ring
                    thing &= 5 if (x + y) % 2 else 10
            if thing == 36:
                inks = [shade("sand", 0.9)] * 2
            tiles[y][x] = inks[0] << 24 | inks[1] << 16 | (0x80 | split | r.randrange(4) << 1) << 8 | thing
    save("villages.bin", b"".join(struct.pack(">4l", x * TILE + TILE // 2, y * TILE + TILE // 2, h[y][x], 0) for x, y in squares))
    return tiles


def find_villages(h, r):
    """Low land by the sea, made flat for houses; and where a lighthouse stands."""
    out, chosen, squares = {}, [], []
    places = [(x, y) for y in range(N) for x in range(N)]
    r.shuffle(places)
    far = lambda a, b: math.hypot(min(abs(a[0] - b[0]), N - abs(a[0] - b[0])), min(abs(a[1] - b[1]), N - abs(a[1] - b[1])))
    for x, y in places:
        near = [h[(y + j) % N][(x + i) % N] for j in range(-1, 5) for i in range(-1, 5)]
        inner = [h[(y + j) % N][(x + i) % N] for j in range(4) for i in range(4)]
        if min(inner) < 700 or max(inner) > 7000 or any(far((x, y), c) < 20 for c in chosen):
            continue
        if not any(v == 0 for v in near) and r.random() < 0.8:
            continue
        chosen.append((x, y))
        squares.append(((x + 1) % N, (y + 1) % N))
        level = sum(inner) / 16
        for j in range(4):
            for i in range(4):
                h[(y + j) % N][(x + i) % N] = int(level + (h[(y + j) % N][(x + i) % N] - level) * 0.15)
        for j in range(3):
            for i in range(3):
                if (i, j) != (1, 1) and r.random() < 0.72:
                    out[((x + i) % N, (y + j) % N)] = r.choice([32, 33])
        flat = [((x + i) % N, (y + j) % N) for i in (1, 2) for j in (1, 2)]    # the square in the middle is quite flat
        level = sum(h[b][a] for a, b in flat) // 4
        for a, b in flat:
            h[b][a] = level
        out[squares[-1]] = 36
        if len(chosen) == 9:
            break
    lights = 0
    for x, y in places:                                                 # a cape: sea on most sides
        c = corners(h, x, y)
        round_it = [h[(y + j) % N][(x + i) % N] for j in range(-2, 4) for i in range(-2, 4)]
        if min(c) > 350 and max(c) < 5000 and sum(v == 0 for v in round_it) >= 17 and all(far((x, y), k) > 14 for k in chosen):
            out[(x, y)] = 34
            chosen.append((x, y))
            lights += 1
            if lights == 5:
                break
    print(f"{len(chosen) - lights} villages, {lights} lighthouses")
    return out, squares


# ── The colours ──────────────────────────────────────────────────────────────────

HAZED = [0.0, 0.17, 0.35, 0.54, 0.73, 0.90]
WHITE, DARK = (255, 250, 236), (16, 44, 70)     # the words and the shadow under them: always the same
# a time of the day: the haze; the sky from the horizon up, but for the haze, and the sea from near to far; what the land's
# dark and its light shades are multiplied by; the sun or the moon, the stars, the clouds (two), what glitters on the sea; the ship
DAYS = [
    ("night", (46, 58, 96), [(30, (38, 50, 90)), (90, (24, 34, 72)), (180, (12, 18, 48)), (256, (8, 12, 36))],
     [(0, (8, 20, 42)), (60, (14, 30, 58)), (150, (30, 44, 78))], (0.30, 0.36, 0.58), (0.27, 0.34, 0.50),
     (236, 238, 226), (206, 214, 236), (56, 68, 108), (48, 58, 98), (120, 140, 180), (0.40, 0.46, 0.66)),
    ("dawn", (252, 208, 188), [(24, (246, 190, 184)), (70, (206, 172, 200)), (140, (140, 142, 196)), (256, (74, 92, 156))],
     [(0, (38, 70, 104)), (50, (66, 98, 130)), (130, (158, 152, 164)), (190, (222, 186, 178))], (0.76, 0.74, 0.96), (0.86, 0.80, 0.90),
     (255, 236, 206), (206, 176, 204), (255, 226, 206), (228, 176, 184), (230, 214, 216), (0.88, 0.84, 0.94)),
    ("morning", (226, 232, 226), [(30, (198, 222, 230)), (90, (148, 198, 230)), (170, (100, 160, 216)), (256, (66, 122, 190))],
     [(0, (20, 88, 122)), (50, (44, 116, 146)), (130, (128, 172, 184)), (190, (190, 212, 214))], (0.98, 1.06, 1.06), (1.0, 1.10, 1.02),
     (255, 250, 220), (148, 198, 230), (255, 254, 244), (226, 234, 238), (232, 244, 240), (1.0, 1.0, 1.0)),
    ("day", (208, 228, 238), [(30, (176, 214, 236)), (90, (122, 188, 234)), (170, (78, 148, 218)), (256, (48, 108, 190))],
     [(0, (12, 96, 138)), (50, (28, 124, 160)), (130, (104, 172, 194)), (190, (172, 208, 220))], (1.10, 1.16, 1.12), (1.0, 1.10, 1.06),
     (255, 252, 230), (122, 188, 234), (255, 255, 252), (232, 240, 246), (226, 246, 248), (1.0, 1.0, 1.0)),
    ("evening", HAZE, [(18, (250, 184, 146)), (48, (232, 150, 140)), (92, (168, 122, 150)), (150, (98, 100, 150)), (210, (56, 76, 130)),
                       (256, (36, 54, 104))],
     [(0, (22, 66, 92)), (30, (30, 84, 106)), (70, (62, 112, 126)), (120, (124, 146, 144)), (180, (206, 178, 154))], (1.0, 1.0, 1.0),
     (1.0, 1.0, 1.0), (255, 236, 190), (255, 214, 158), (252, 206, 176), (206, 146, 156), (176, 200, 196), (1.0, 1.0, 1.0)),
    ("dusk", (184, 124, 146), [(18, (160, 108, 146)), (60, (104, 84, 140)), (120, (58, 60, 118)), (190, (32, 38, 88)), (256, (18, 24, 62))],
     [(0, (14, 40, 68)), (50, (26, 54, 84)), (120, (76, 78, 112)), (180, (140, 104, 134))], (0.58, 0.56, 0.78), (0.62, 0.54, 0.70),
     (255, 206, 160), (232, 200, 206), (150, 106, 146), (116, 88, 138), (140, 124, 160), (0.70, 0.62, 0.80)),
]


def along(stops, i):
    for (a, p), (b, q) in zip(stops, stops[1:]):
        if i <= b:
            return mix(p, q, (i - a) / (b - a))
    return stops[-1][1]


def longs(colours):
    return b"".join(struct.pack(">I", 0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]) for c in colours)


def greyed(c, far=None):
    """The colour under a grey sky."""
    light = (c[0] * 3 + c[1] * 5 + c[2] * 2) / 10
    c = mix(c, (light * 0.95, light * 0.99, light * 1.05), 0.62)
    c = tuple(v * 0.88 for v in c)
    return tuple(max(0, min(255, int(round(v)))) for v in (mix(c, far, 0.5) if far else c))


def make_day(haze, sky, sea, dark, light, sun, star, cloud, cloud_2, wave, ship, grey):
    def tinted(name, k, c):
        n = AT[name][1]
        t = k / (n - 1) if n > 1 else 0.5
        return tuple(min(255, int(round(v * (a + (b - a) * t)))) for v, a, b in zip(c, dark, light))
    sky, sea = [(0, haze)] + sky, sea + [(230, haze), (256, haze)]
    land = [tinted(name, k, c) for name, colours in SHADES for k, c in enumerate(colours)]
    if grey:
        haze = greyed(haze)
        land, sea = [greyed(c) for c in land], [(i, haze if c == sea[-1][1] else greyed(c)) for i, c in sea]
        sky = [(i, haze if i == 0 else greyed(c, haze)) for i, c in sky]
        sun, star, cloud, cloud_2, wave = mix(haze, WHITE, 0.25), greyed(star, haze), greyed(cloud, haze), greyed(cloud_2, haze), greyed(wave)
        ship = tuple(v * 0.86 for v in ship)
    out = [haze, WHITE, sun, star, cloud, cloud_2, wave, DARK]
    for level in range(LEVELS):
        out += [mix(c, haze, HAZED[level]) for c in land]
    out += [along(sky, i) for i in range(256)] + [along(sea, i) for i in range(256)]
    return longs(out + [tuple(int(v * 128) for v in ship)])


def make_colours():
    days = b"".join(make_day(*d[1:], grey) for d in DAYS for grey in (False, True))
    save("days.bin", days)
    palette = days[2 * 4 * (OBJECTS + 512 + 1) * [d[0] for d in DAYS].index("evening"):][:OBJECTS * 4]
    rest = [(0, 0, 0)] * (240 - OBJECTS)
    rest += [(255, 216, 128), (240, 106, 76), (255, 246, 224), (222, 204, 176)]     # a lamp; the post's coral, paper and its edge, …
    rest += [(150, 100, 64), (96, 62, 46), (38, 52, 84), (88, 156, 160)]            # … the bag, its shadow, ink and sea green
    rest += [(255, 190, 72), (250, 160, 40), (206, 112, 30), (150, 74, 30)]         # the next ring: its face, and its rims
    rest += [(255, 246, 230), (234, 218, 204), (190, 170, 172), (138, 118, 136)]    # ... and the ones after it
    save("colours.bin", palette + longs(rest))
    r = random.Random(1961)
    save("stars.bin", b"".join(struct.pack(">2H", r.randrange(1, 65536), int(8 + 190 * r.random() ** 0.8)) for _ in range(110)) + bytes(4))
    dark = list(range(256))
    for i in range(FIRST):
        dark[i] = 7
    darker = {"sand": 0, "grass": 0, "heath": 0, "rock": 0, "snow": 0, "pine": 0, "wood": 0, "wall": 0, "roof": 0}
    for level in range(LEVELS):
        for name, (first, n) in AT.items():
            for k in range(n):
                dark[FIRST + level * len(COLOURS) + first + k] = FIRST + level * len(COLOURS) + first + darker[name]
    save("dark.bin", bytes(dark))


# ── The course ───────────────────────────────────────────────────────────────────

def make_course(h):
    """Twelve rings on a line that winds round the map, each higher than the land on the way to it."""
    rings, points = 12, []
    for i in range(rings):
        a = 2 * math.pi * i / rings
        d = 34 + 9 * math.sin(3 * a + 0.6)
        points.append((64 + d * math.cos(a), 64 + d * math.sin(a)))
    ground = lambda x, y: h[int(y) % N][int(x) % N]
    out = []
    for i, (x, y) in enumerate(points):
        ax, ay = points[i - 1]
        bx, by = points[(i + 1) % rings]
        near = max(ground(x + p, y + q) for p in range(-1, 3) for q in range(-1, 3))
        z = near + 5600 + 1700 * math.sin(i * 2.3)
        way = math.atan2(-(bx - ax), by - ay)                           # against the clock from north, as the ship's
        out.append((int(x * TILE), int(y * TILE), int(z), int(way / (2 * math.pi) * 65536) & 0xFFFF))
    save("course.bin", b"".join(struct.pack(">3l2H", x, y, z, w, 0) for x, y, z, w in out))


# ── The game's name, and a stamp ──────────────────────────────────────────────────

def near(p, lines):
    """How far it is from the point to the nearest of the lines, each a list of points."""
    best = 1e9
    for line in lines:
        for (ax, ay), (bx, by) in zip(line, line[1:]):
            dx, dy = bx - ax, by - ay
            t = max(0, min(1, ((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy or 1)))
            best = min(best, math.hypot(p[0] - ax - dx * t, p[1] - ay - dy * t))
    return best


def arc(x, y, rx, ry, a, b, n=24):
    return [(x + rx * math.cos(math.radians(a + (b - a) * i / n)), y + ry * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


def make_title():
    """SKYLARK, drawn with a round pen, a letter a sprite; white with an edge and a shadow."""
    L, R, T, B, M = 17, 45, 13, 49, 31                                  # the letters' sides, top, foot and middle
    k = [[(L, T), (L, B)], [(R, T), (L + 3, M + 2)], [(L + 11, M - 3), (R, B)]]
    letters = {
        "S": [arc(M, T + 9, 13, 9, -25, -270) + arc(M, B - 9, 14, 9, -90, 155)],
        "K": k,
        "Y": [[(L - 1, T), (M, M + 2)], [(R + 1, T), (M, M + 2)], [(M, M + 2), (M, B)]],
        "L": [[(L + 2, T), (L + 2, B), (R, B)]],
        "A": [[(L - 2, B), (M, T), (R + 2, B)], [(L + 5, B - 11), (R - 5, B - 11)]],
        "R": [[(L, B), (L, T), (M + 3, T)] + arc(M + 3, T + 10, 11, 10, -90, 90) + [(L, T + 20)], [(M + 1, T + 20), (R, B)]],
    }
    out = b""
    for c in "SKYLARK":
        for y in range(64):
            for x in range(64):
                d = near((x, y), letters[c])
                shadow = near((x - 3, y - 4), letters[c])
                out += bytes([1 if d <= 4.6 else 7 if d <= 6.4 or shadow <= 5.4 else 0])
    save("title.bin", out)


def make_stamp():
    """The ship over a hill in the evening, with teeth round it."""
    SKY, SUN, HILL, SEA, PAPER = 249, 240, 247, 246, 242
    W, H = 40, 44
    out = bytearray()
    for y in range(H):
        for x in range(W):
            tooth = (x % 5 == 2 and y in (0, H - 1)) or (y % 5 == 2 and x in (0, W - 1))
            c = 0 if tooth else PAPER
            if 3 <= x < W - 3 and 3 <= y < H - 3:
                c = SKY if y < 14 else 248 if y < 22 else SUN
                if math.hypot(x - 28, y - 22) < 6:
                    c = PAPER
                if y > 27 + 4 * math.sin(x / 5.5) or y > 34:
                    c = HILL
                if y > 34 + 1.2 * math.sin(x / 3.0):
                    c = SEA
                wing = abs(x - 15) <= 9 and abs(y - 13 - abs(x - 15) * -0.28) <= 1.1
                if wing or math.hypot((x - 15) / 1.0, (y - 14) / 1.3) < 2.4:
                    c = PAPER if abs(x - 15) < 6 else 241
            out.append(c)
    save("stamp.bin", bytes(out))


# ── The aircraft ─────────────────────────────────────────────────────────────────

# Every section of a part has the same shape, larger or smaller: the faces between them are then flat, and solid.i draws
# each as one instead of as two triangles
def oval(y, w, z=0.0, n=6, up=0.86, down=0.68):
    up, down, out = up * w, down * w, []
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        s = math.sin(a)
        out.append((w * math.cos(a), y, z + (up if s > 0 else down) * s))
    return out[::-1]                                                    # (from behind, against the clock)


def whole(p):
    """Each face turned to look out from the part's middle."""
    mid = [sum(c[i] for c in p.points) / len(p.points) for i in range(3)]
    faces = []
    for a, b, c, k, e in p.faces:
        A, B, C = (p.points[i] for i in (a, b, c))
        u, v = [B[i] - A[i] for i in range(3)], [C[i] - A[i] for i in range(3)]
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        if sum(n[i] * ((A[i] + B[i] + C[i]) / 3 - mid[i]) for i in range(3)) < 0:
            b, c, e = c, b, (e & 2) | (e & 4) >> 2 | (e & 1) << 2
        faces.append((a, b, c, k, e))
    p.faces = faces
    return p


def together(name, parts):
    """Several of them as one part."""
    out = Part(name)
    for p in parts:
        first = len(out.points)
        out.points += p.points
        out.faces += [(a + first, b + first, c + first, k, e) for a, b, c, k, e in p.faces]
    return out


def biplane():
    """The one the post is flown with, seen from behind: two wings, an open cockpit, wheels, and a propeller that turns."""
    CREAM, SHADE, CORAL, DARK, GLASS, WOOD, LEATHER = range(7)
    colours = [0xF6ECDC, 0xB9B4C4, 0xF06A4C, 0x3E4560, 0x4CC8D8, 0xE0A860, 0x8C5A40]

    def loft(sections, colour, name="", ends=False):
        """(Without its ends, where nobody looks.)"""
        p = Part(name)
        p.loft(sections, colour, ends)
        return whole(p)

    def sheet(corners, colour):
        """Flat, and seen from both sides: a strut or a blade needs no more, and each face costs time."""
        p = Part("")
        p.face(corners, colour)
        p.face(corners[::-1], colour)
        return p

    def rod(a, b, r, colour):
        """A thin strut between two points."""
        return sheet([(a[0] - r, a[1], a[2]), (a[0] + r, a[1], a[2]), (b[0] + r, b[1], b[2]), (b[0] - r, b[1], b[2])], colour)

    hull = loft([oval(-15, 0.55, 0.7), oval(1, 2.3), oval(8, 2.3)], lambda s, i: SHADE if i in (0, 1, 2) and s < 1 else CORAL, "Hull", True)
    cowl = loft([oval(8, 2.5, 0, 6, 1, 1), oval(11, 2.2, 0, 6, 1, 1)], [DARK], "Engine")

    def wing(name, x, z, front, back, rise):
        """Both its halves in one: a tip, the middle, the other tip."""
        def section(at, size):                                          # (all of the same shape, so that the faces are flat)
            h, y, half = z + rise * abs(at) / x, (front + back) / 2, size * (front - back) / 2
            return [(at, y + half, h + 0.35 * size), (at, y, h + 0.8 * size), (at, y - half, h - 0.35 * size), (at, y, h - 0.45 * size)]
        tip = x * 0.72
        return [loft([section(a, m), section(b, n)], lambda s, i, k=k: k if i in (0, 1) or k == CORAL else SHADE, name)
                for k, a, m, b, n in ((CORAL, -x, 0.6, -tip, 1), (CREAM, -tip, 1, tip, 1), (CORAL, tip, 1, x, 0.6))]
    upper = together("Upper wing", wing("", 18, 5.8, 8.0, 0.6, 0.3))
    lower = together("Lower wing", wing("", 16, -1.5, 5.8, -1.0, 1.0))
    rods = []
    for side in (-1, 1):
        for y0, y1 in ((4.8, 6.6), (0.2, 1.8)):
            rods.append(rod((side * 11.5, y0, -0.9), (side * 12.2, y1, 5.8), 0.24, WOOD))
        rods.append(rod((side * 1.5, 4.6, 1.2), (side * 2.7, 5.2, 5.6), 0.2, WOOD))
        rods.append(rod((side * 1.4, 4.0, -1.0), (side * 3.4, 4.6, -4.6), 0.26, WOOD))
    struts = together("Struts", rods)
    wheels = []
    for side in (-1, 1):
        disc = lambda x: [(side * x, 4.4 + 1.6 * math.cos(math.pi * i / 4), -4.7 + 1.6 * math.sin(math.pi * i / 4)) for i in range(8)]
        w = Part("")                                                    # its two sides, and what one sees of it from behind
        w.face(disc(3.3), CREAM)
        w.face(disc(4.1), CREAM)
        wheels += [whole(w), sheet([(side * 3.3, 4.4, -6.3), (side * 4.1, 4.4, -6.3), (side * 4.1, 4.4, -3.1), (side * 3.3, 4.4, -3.1)], DARK)]
    wheels = together("Wheels", wheels)

    def flat(x, y, half, thick):
        return [(x, y + half, 1.0), (x, y, 1.0 + thick), (x, y - half, 1.0), (x, y, 1.0 - thick)]
    tail = [loft([flat(side * 0.3, -12.4, 2.4, 0.3), flat(side * 6.4, -13.6, 1.44, 0.18)],
                 lambda s, i: CREAM if i in (0, 1) else SHADE) for side in (-1, 1)]
    slab = lambda z, y, half, t: [(-t, y + half, z), (t, y + half, z), (t, y - half, z), (-t, y - half, z)]
    tail.append(loft([slab(1.0, -13.1, 2.7, 0.28), slab(5.2, -14.9, 1.62, 0.168)], [CORAL], ends=True))
    tail = together("Tail", tail)
    screen = loft([oval(1.6, 1.2, 1.7, 4, 1.5, 0.2), oval(2.8, 0.6, 1.7, 4, 1.5, 0.2)], [GLASS], "Windscreen")
    head = loft([oval(-1.7, 0.95, 2.9, 5, 1, 1), oval(0.1, 0.95, 2.9, 5, 1, 1)], [LEATHER], ends=True)
    scarf = sheet([(0.4, -1.7, 2.4), (-0.4, -1.7, 2.1), (-1.1, -5.2, 2.7), (-0.3, -5.2, 3.0)], CREAM)
    pilot = together("Pilot", [head, scarf])
    blades = []
    for side in (-1, 1):
        def cut(x, wide):                                               # (twisted, as a screw)
            c, s = math.cos(0.6) * wide, math.sin(0.6) * wide * side
            return [(side * x, 11.9 - s, c), (side * x, 11.9 + s, -c)]
        for x0, w0, x1, w1, k in ((0, 0.5, 4.4, 0.95, WOOD), (4.4, 0.95, 6.6, 0.5, CORAL)):
            blades.append(sheet(cut(x0, w0) + cut(x1, w1)[::-1], k))
    propeller = together("Propeller", blades)
    write_n68m(os.path.join(OUT, "biplane.n68m"), colours, [hull, cowl, upper, lower, struts, wheels, tail, screen, pilot, propeller])


def jet():
    """The small one without a propeller; its nose, too, is at the far end, along y."""
    CREAM, SHADE, CORAL, DARK, GLASS, FIRE = range(6)
    colours = [0xF6ECDC, 0xB9B4C4, 0xF06A4C, 0x3E4560, 0x4CC8D8, 0xFFD27A]

    hull = Part("Hull")
    hull.loft([oval(-13, 1.6), oval(-2, 3.0), oval(9, 2.1), oval(17, 0.35)],
              lambda s, i: CORAL if s == 2 else SHADE if i in (0, 1, 2) else CREAM)
    glass = Part("Cockpit")
    glass.loft([oval(-4, 0.4, 2.2, 4, 1.3, 0.3), oval(1.5, 1.5, 2.0, 4, 1.3, 0.3), oval(8, 0.4, 1.5, 4, 1.3, 0.3)], [GLASS], ends=False)
    parts = [whole(hull), whole(glass)]
    for side, name in ((-1, "Left"), (1, "Right")):
        wing = Part(name + " wing")
        def section(x, front, back, z, thick):
            return [(side * x, front, z), (side * x, (front + back) / 2, z + thick), (side * x, back, z), (side * x, (front + back) / 2, z - thick)]
        wing.loft([section(1.5, 6, -6, -0.2, 0.75), section(11, 1.5, -6.5, 0.9, 0.5), section(18, -5, -9, 2.2, 0.25)],
                  lambda s, i: CORAL if s == 1 else SHADE if i in (2, 3) else CREAM)
        parts.append(whole(wing))
        fin = Part(name + " fin")
        def slab(z, front, back, x, t):
            return [(side * x - t, front, z), (side * x + t, front, z), (side * x + t, back, z), (side * x - t, back, z)]
        fin.loft([slab(0.8, -8, -13.5, 1.5, 0.3), slab(6.0, -12.5, -15.5, 3.6, 0.15)], lambda s, i: CORAL)
        parts.append(whole(fin))
        pod = Part(name + " engine")
        ring = lambda y, r: [(side * 5 + r * math.cos(2 * math.pi * i / 5), y, 0.1 + r * math.sin(2 * math.pi * i / 5)) for i in range(5)][::-1]
        pod.loft([ring(-9.5, 1.3), ring(1, 1.3), ring(4, 0.6)], [DARK], ends=False)
        pod.face(ring(-9.5, 1.3), FIRE)
        pod.face(ring(4, 0.6)[::-1], SHADE)
        parts.append(whole(pod))
    write_n68m(os.path.join(OUT, "skylark.n68m"), colours, parts)


if __name__ == "__main__":
    land = make_land()
    tiles = make_tiles(land)
    sea = sum(not any(corners(land, x, y)) for y in range(N) for x in range(N))
    print(f"sea: {100 * sea // (N * N)} %")
    save("height.bin", b"".join(struct.pack(">h", v) for row in land for v in row))
    save("tiles.bin", b"".join(struct.pack(">I", v) for row in tiles for v in row))
    make_colours()
    make_course(land)
    make_title()
    make_stamp()
    biplane()
    jet()
