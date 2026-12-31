#!/usr/bin/env python3
"""Makes the world of Skylark (HD/examples/asm/skylark):

    python3 tools/assets/examples/asm/skylark/make_assets.py

  height.bin    128 x 128 words: how high the land is at each corner of the tiles; 0 is the sea. It goes round:
                what is off one side is on the other
  tiles.bin     128 x 128 longs: a tile's two halves' shades, how it is cut in two and what stands on it
  colours.bin   the palette: 256 longs
  sky.bin       the sky's colours, from the horizon up, and the sea's, from near to far: 256 longs each
  dark.bin      what each colour is in the shadow
  course.bin    the rings: x, y, z and the way they are flown through
  skylark.n68m  the ship: an object of Solid's, to be opened and changed there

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
OBJECTS = 176                                   # the ship's: 72 of them, and the rings' after them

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
    villages = find_villages(h, r)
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
            tiles[y][x] = inks[0] << 24 | inks[1] << 16 | (0x80 | split | r.randrange(4) << 1) << 8 | thing
    return tiles


def find_villages(h, r):
    """Low land by the sea, made flat for houses; and where a lighthouse stands."""
    out, chosen = {}, []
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
        level = sum(inner) / 16
        for j in range(4):
            for i in range(4):
                h[(y + j) % N][(x + i) % N] = int(level + (h[(y + j) % N][(x + i) % N] - level) * 0.15)
        for j in range(3):
            for i in range(3):
                if (i, j) != (1, 1) and r.random() < 0.72:
                    out[((x + i) % N, (y + j) % N)] = r.choice([32, 33])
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
    return out


# ── The colours ──────────────────────────────────────────────────────────────────

SKY = [(0, HAZE), (18, (250, 184, 146)), (48, (232, 150, 140)), (92, (168, 122, 150)), (150, (98, 100, 150)), (210, (56, 76, 130)),
       (256, (36, 54, 104))]
SEA = [(0, (22, 66, 92)), (30, (30, 84, 106)), (70, (62, 112, 126)), (120, (124, 146, 144)), (180, (206, 178, 154)), (230, HAZE), (256, HAZE)]
HAZED = [0.0, 0.17, 0.35, 0.54, 0.73, 0.90]


def along(stops, i):
    for (a, p), (b, q) in zip(stops, stops[1:]):
        if i <= b:
            return mix(p, q, (i - a) / (b - a))
    return stops[-1][1]


def longs(colours):
    return b"".join(struct.pack(">I", 0xFF000000 | c[0] << 16 | c[1] << 8 | c[2]) for c in colours)


def make_colours():
    palette = [HAZE, (255, 250, 236), (255, 236, 190), (255, 214, 158), (252, 206, 176), (206, 146, 156), (176, 200, 196), (16, 44, 70)]
    for level in range(LEVELS):
        palette += [mix(c, HAZE, HAZED[level]) for c in COLOURS]
    palette += [(0, 0, 0)] * (256 - 8 - len(palette))
    palette += [(255, 190, 72), (250, 160, 40), (206, 112, 30), (150, 74, 30)]      # the next ring: its face, and its rims
    palette += [(255, 246, 230), (234, 218, 204), (190, 170, 172), (138, 118, 136)] # ... and the ones after it
    save("colours.bin", longs(palette))
    save("sky.bin", longs([along(SKY, i) for i in range(256)]) + longs([along(SEA, i) for i in range(256)]))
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


# ── The ship ─────────────────────────────────────────────────────────────────────

def ship():
    """Seen from behind it is flown: its nose is at the far end, along y."""
    CREAM, SHADE, CORAL, DARK, GLASS, FIRE = range(6)
    colours = [0xF6ECDC, 0xB9B4C4, 0xF06A4C, 0x3E4560, 0x4CC8D8, 0xFFD27A]

    # Every section of a part has the same shape, larger or smaller: the faces between them are then flat, and solid.i draws
    # each as one instead of as two triangles
    def oval(y, w, z=0.0, n=6, up=0.86, down=0.68):
        up, down, out = up * w, down * w, []
        for i in range(n):
            a = 2 * math.pi * (i + 0.5) / n
            s = math.sin(a)
            out.append((w * math.cos(a), y, z + (up if s > 0 else down) * s))
        return out[::-1]                                                # (from behind, against the clock)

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
    ship()
