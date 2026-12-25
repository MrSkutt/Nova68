#!/usr/bin/env python3
"""Updraft's data: the path the camera flies, the tunnel round it, the ship, the enemies, and assets.i.

Level 1 is a tunnel, a bend and a shaft. Level 2 is laid out from the pieces in ICE_PATH, and
may go any way and across itself. The rock is drawn round the path pixel by pixel and cut
into 16 x 16 tiles, equal ones kept once. A pixel of rock is a pixel that stops you, so the
picture is the collision map as well. Level 2's files end in 2. Level 3, the circuits, is not
rock but square: corridors cut in a circuit board, with chips in the way, see BOARD_PATH.

    python3 tools/assets/examples/asm/updraft/make_assets.py
"""
import math, random, re, struct
from pathlib import Path

OUT = Path(__file__).resolve().parents[5] / 'HD/examples/asm/updraft'
SW, SH = 320, 240
RIGHT, RADIUS, UP = 800, 170, 900       # the tunnel, the bend, the shaft (pixels)
MAP = 84                                # tiles each way
SIZE = MAP * 16
X0, YC = SW // 2, UP + RADIUS + SH // 2 # where the path starts
X1 = X0 + RIGHT                         # where the bend starts
XV = X1 + RADIUS                        # the shaft's middle
BEND = RADIUS * math.pi / 2
rnd = random.Random(68)

# --- The path: x, y, angle (65536 a turn, clockwise), 0; a pixel further on each row ---
rows = []
length = int(RIGHT + BEND + UP)
for s in range(length):
    if s < RIGHT: x, y, a = X0 + s, YC, 0
    elif s < RIGHT + BEND:
        t = (s - RIGHT) / RADIUS
        x, y, a = X1 + RADIUS * math.sin(t), YC - RADIUS + RADIUS * math.cos(t), -t
    else: x, y, a = XV, YC - RADIUS - (s - RIGHT - BEND), -math.pi / 2
    rows.append(struct.pack('>4H', round(x), round(y), round(a / math.tau * 65536) & 65535, 0))
(OUT / 'path.bin').write_bytes(b''.join(rows))

# --- Rock that repeats every n pixels: facets round scattered points ---
def facets(n, count):
    pts = [(rnd.random() * n, rnd.random() * n, rnd.random(), rnd.uniform(-1, 1), rnd.uniform(-1, 1)) for _ in range(count)]
    out = []
    for y in range(n):
        for x in range(n):
            best = second = 1e9; hit = None
            for p in pts:
                dx = (x - p[0] + n / 2) % n - n / 2
                dy = (y - p[1] + n / 2) % n - n / 2
                d = dx * dx + dy * dy
                if d < best: second, best, hit = best, d, (p, dx, dy)
                elif d < second: second = d
            p, dx, dy = hit
            crack = math.sqrt(second) - math.sqrt(best)
            v = 0.35 + 0.4 * p[2] - 0.022 * (dx + dy) * (64 / n) ** .5
            out.append(max(0, min(1, v * (0.45 if crack < 1.3 else 1))))
    return out

near, far = facets(64, 20), facets(128, 22)
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
def shade(v, x, y, steps):
    return max(0, min(steps - 1, int(v * steps + (BAYER[(y & 3) * 4 + (x & 3)] + .5) / 16 - .5)))

# --- How wide the tunnel is on each side, at s along it ---
def waves(seed):
    r = random.Random(seed)
    w = [(r.uniform(.8, 1.2) * m, r.random() * math.tau, a) for m, a in ((1 / 47, 7), (1 / 19, 4), (1 / 7, 2), (1 / 2.7, .8))]
    return lambda s: sum(a * math.sin(s * f + p) for f, p, a in w)
wave = {-1: waves(1), 1: waves(2)}
# spurs of rock: where, which side, how far in, how wide
SPURS = [(330, 1, 34, 30), (450, -1, 36, 26), (590, 1, 42, 34), (690, -1, 30, 28),
         (1240, -1, 42, 36), (1370, 1, 46, 34), (1510, -1, 38, 30), (1620, 1, 50, 40), (1760, -1, 40, 30)]
CAVE = length - 170                     # where the shaft opens into it; its roof is ROOF down
ROOF = 20
cache = {}
def half(s, side):
    k = (int(s * 2), side)
    if k not in cache:
        t = max(0, min(1, (s - RIGHT) / BEND))
        w = 80 + 18 * t + wave[side](s)
        t = max(0, min(1, (s - CAVE) / 60))
        w += 42 * t * t * (3 - 2 * t)           # the boss's cave
        for at, sd, deep, wide in SPURS:
            if sd == side and abs(s - at) < wide: w -= deep * (1 - abs(s - at) / wide) ** 1.3
        cache[k] = w
    return cache[k]

img = bytearray(SIZE * SIZE)
for y in range(SIZE):
    for x in range(SIZE):
        if y >= YC - RADIUS and x >= X1:
            dx, dy = x - X1, y - (YC - RADIUS)
            d = math.hypot(dx, dy) - RADIUS
            s = RIGHT + math.atan2(dx, dy) * RADIUS
        elif x < X1: s, d = x - X0, y - YC
        else: s, d = RIGHT + BEND + (YC - RADIUS - y), x - XV
        side = 1 if d >= 0 else -1
        deep = abs(d) - half(s, side)
        if s > length: deep = max(deep, ROOF + wave[1](x) * .6 - y)
        if deep < 0: continue
        v = near[(y & 63) * 64 + (x & 63)]
        if deep < 1.5: c = 15 if side < 0 or s > RIGHT + BEND / 2 else 16
        else: c = 1 + shade(v * (.32 + .75 * max(0, 1 - deep / 34) ** 1.4), x, y, 14)
        img[y * SIZE + x] = c

def cut(pic, n):
    tiles, seen, cells = [bytes(256)], {bytes(256): 0}, []
    for ty in range(n // 16):
        for tx in range(n // 16):
            t = b''.join(bytes(pic[(ty * 16 + r) * n + tx * 16:][:16]) for r in range(16))
            if t not in seen: seen[t] = len(tiles); tiles.append(t)
            cells.append(seen[t])
    assert len(tiles) <= 4096
    return b''.join(tiles), struct.pack(f'>{len(cells)}H', *cells), len(tiles)
tiles, cells, n_near = cut(img, SIZE)
(OUT / 'tiles.bin').write_bytes(tiles); (OUT / 'map.bin').write_bytes(cells)
back = bytes(32 + shade(far[i] * .9, i % 128, i // 128, 10) for i in range(128 * 128))
tiles, cells, _ = cut(back, 128)
(OUT / 'far_tiles.bin').write_bytes(tiles); (OUT / 'far_map.bin').write_bytes(cells)

# --- Sprites, all flying right; each symmetric, so it turns well ---
SHIP = """
......dd........................
......dmd.......................
.....ddmmd......................
......dmmmd.....................
..rr..dmmlmdd...................
..rmmmmmmllmmddd................
.ddmmmmllllllmmmddd.............
dgddmmllllllllccbmmmdd..........
dggdmllwwwwwlccbbbllmmmdddd.....
dgddmlwwwwwwlcbbbblllllmmmmmmdd.
dgddmllllllllccbbblllllllllllllw
"""
half_ship = SHIP.strip('\n').split('\n')
rows_ = half_ship + half_ship[-2::-1]
CH = {'.': 0, 'd': 48, 'm': 49, 'l': 50, 'w': 51, 'r': 52, 'c': 53, 'b': 54, 'g': 55}
assert all(len(r) == 32 for r in rows_), [len(r) for r in rows_]
sprites = [('SHIP', 32, len(rows_), bytes(CH[c] for r in rows_ for c in r))]
def shape(name, w, h, f):
    sprites.append((name, w, h, bytes(f((x + .5) / w * 2 - 1, (y + .5) / h * 2 - 1) for y in range(h) for x in range(w))))
def flame(x, y):
    v = 1 - abs(y) / max(.05, (x + 1) / 2) ** .7
    return 0 if v <= 0 else 56 + min(3, int((v * .5 + (x + 1) / 4) * 4))
shape('FLAME', 20, 9, flame)
def bolt(x, y):
    r = math.hypot(x, y)
    return 0 if r > 1 else 60 + min(3, int((1 - r) * 6))
shape('SHOT', 14, 5, bolt)
shape('SPARK', 7, 7, lambda x, y: 0 if math.hypot(x, y) > 1 else 56 + min(3, int((1 - math.hypot(x, y)) * 5)))
def mirrored(name, text):
    half = text.strip('\n').split('\n')
    full = half + half[-2::-1]
    assert len({len(r) for r in full}) == 1, name
    sprites.append((name, len(full[0]), len(full), bytes(EN[c] for r in full for c in r)))
EN = {'.': 0, 'd': 64, 'm': 65, 'l': 66, 'w': 67, 'r': 68, 'o': 69}
DRONE_ART = """
......dddd......
...d.dmmmmd.d...
..dmdmllllmdmd..
...dmllwwllmd...
..dmllddddllmd..
.dmlldrrrrdllmd.
.dmlwdroordlwmd.
ddmlwdrwwrdlwmdd
"""
mirrored('DRONE', DRONE_ART)
mirrored('HUNTER', """
......dddd..............
.....dmmmmdd............
....dmllmmmmdd..........
.....ddmllmmmmdd........
..dd...dmlllmmmmddd.....
.dmmddddmllwllllmmmddd..
.dmllmmmmllwwddddllmmmdd
drollllllllwdrroodwllllw
""")
mirrored('TURRET', """
dd..............
dmddd...........
dmmmmdd.........
dmllmmmd........
dmlllmmmddddddd.
dmllwllmmmmmmmmd
dmlwdddlllllllld
dmlwdrodwwwwwwrr
""")
def ball(x, y):
    r = math.hypot(x, y)
    return 0 if r > 1 else 72 + min(3, int((1 - r) * 6))
shape('BALL', 9, 9, ball)

# The powers a drone can carry: it is in gold, the last of its line (see drop below)
WIDE, RAPID, SHIELD = 1, 2, 3

# --- The enemies: a row each, in the order they come ---
# w: the camera's frame it comes, its kind, its place across the path (pixels), how far it
# swings, frames until it shoots (0 = never), x, y and angle (the cannons', on the rock; a
# drone's angle is the power it carries)
DRONE, HUNTER, TURRET = 0, 1, 2
COMES = 230                             # how far ahead of the screen's middle they come
foes = []
def wave(at, n, across, swing, shooter=-1, drop=0):
    for i in range(n): foes.append((at + i * 13, DRONE, across, swing, 45 if i == shooter else 0, 0, 0, drop if i == n - 1 else 0))
def hunter(at, across): foes.append((at, HUNTER, across, 0, 0, 0, 0, 0))
def chaser(at, across): foes.append((at, HUNTER, across, 1, 0, 0, 0, 0))    # from behind, straight on
def cannon(s, side):
    x, y, a, _ = struct.unpack('>4H', rows[s])
    t = a / 65536 * math.tau
    vx, vy = -math.sin(t) * side, math.cos(t) * side
    d = 0
    while not img[round(y + vy * d) * SIZE + round(x + vx * d)]: d += 1
    d -= 5
    foes.append((max(0, s - COMES), TURRET, 0, 0, 40, round(x + vx * d), round(y + vy * d), (a - side * 16384) & 65535))
wave(60, 5, -25, 22)
wave(170, 5, 25, 22, 2, WIDE)
cannon(395, -1); cannon(520, 1); cannon(645, -1); cannon(765, 1)
hunter(330, -30); hunter(365, 30)
wave(470, 6, 0, 45, 3, SHIELD)
hunter(600, 0)
wave(700, 6, -20, 25, 2)                # these come round the bend
wave(830, 6, 20, 30, 3, RAPID)
cannon(930, 1); cannon(1130, -1); cannon(1180, 1); cannon(1310, -1); cannon(1440, 1)
hunter(1010, -40); hunter(1030, 40)
wave(1100, 7, 0, 55, 3, WIDE)
wave(1260, 5, -40, 20, 2); wave(1266, 5, 40, 20, 3)
hunter(1390, 0); hunter(1420, -40); hunter(1450, 40)
cannon(1580, -1); cannon(1690, 1); cannon(1830, -1); cannon(1840, 1)
wave(1530, 8, 0, 55, 4, SHIELD)
hunter(1650, -20); hunter(1665, 20)
foes.sort()
def write_foes(name):
    foes.sort()
    (OUT / name).write_bytes(b''.join(struct.pack('>HHhhHHHH', *f) for f in foes) + b'\xff\xff' + bytes(14))
write_foes('enemies.bin')

# --- Level 2, the deep ice ----------------------------------------------------------------
# Left, down, aslant, right, and then round in a circle: up, left and down across the tunnel
# you came through. ('go', pixels) or ('left', degrees, radius): turning to the ship's left.
ICE_PATH = [('go', 440), ('left', 90, 170), ('go', 160), ('left', 45, 220), ('go', 200), ('left', 45, 220),
            ('go', 360), ('left', 270, 170), ('go', 528)]
ROOF_AHEAD = struct.unpack('>4H', rows[-1])[1]      # level 1's boss comes from this far ahead (y 0)
def lay(x, y, a):
    pieces, s = [], 0
    for kind, n, *r in ICE_PATH:
        long = n if kind == 'go' else math.radians(n) * r[0]
        pieces.append((s, long, x, y, a, r[0] if r else 0))
        s += long
        if kind == 'go': x, y = x + n * math.cos(a), y + n * math.sin(a)
        else:
            cx, cy = x + r[0] * math.sin(a), y - r[0] * math.cos(a)
            a -= math.radians(n)
            x, y = cx - r[0] * math.sin(a), cy + r[0] * math.cos(a)
    return pieces, s
def place(pieces, s):
    s0, long, x, y, a, r = next(p for p in reversed(pieces) if s >= p[0])
    s -= s0
    if not r: return x + s * math.cos(a), y + s * math.sin(a), a
    b = a - s / r
    return x + r * (math.sin(a) - math.sin(b)), y + r * (math.cos(b) - math.cos(a)), b
pieces, length2 = lay(0, 0, math.pi)
length2 = int(length2)
spots = [place(pieces, s) for s in range(length2)]
left, top = min(p[0] for p in spots) - SW // 2 - 24, min(p[1] for p in spots) - SH // 2 - 24
pieces, _ = lay(-round(left), -round(top), math.pi)
spots = [place(pieces, s) for s in range(length2)]
MAP2 = int(max(max(p[0] for p in spots) + SW // 2, max(p[1] for p in spots) + SH // 2) + 24) // 16 + 1
SIZE = MAP2 * 16
rows = [struct.pack('>4H', round(x), round(y), round(a / math.tau * 65536) & 65535, 0) for x, y, a in spots]
(OUT / 'path2.bin').write_bytes(b''.join(rows))
at_loop = int(pieces[7][0])

# icicles: thin and long; the last ones broad
ICICLES = [(120, 1, 34, 18), (200, -1, 40, 20), (262, 1, 46, 22), (345, -1, 34, 16), (372, -1, 44, 18), (540, 1, 40, 30),
           (735, -1, 46, 26), (800, 1, 40, 22), (905, 1, 36, 24), (1070, -1, 38, 20), (1150, 1, 48, 24), (1225, -1, 40, 22),
           (1330, 1, 34, 24), (1440, -1, 44, 18), (1840, 1, 40, 26), (1980, 1, 50, 30), (2130, 1, 44, 24), (2290, 1, 52, 32),
           (2430, 1, 40, 24), (2870, -1, 34, 24)]
wave2 = {-1: waves(3), 1: waves(4)}
def half2(s, side):
    k = (int(s * 2), side, 2)
    if k not in cache:
        t = max(0, min(1, (s - (length2 - 170)) / 60))
        w = 86 + wave2[side](s) + 54 * t * t * (3 - 2 * t)
        for at, sd, deep, wide in ICICLES:
            if sd == side and abs(s - at) < wide: w -= deep * (1 - abs(s - at) / wide) ** 1.2
        cache[k] = w
    return cache[k]

# How deep in the ice each pixel is: the least of what the pieces say, so tunnels can cross
depth, floor = [99.0] * (SIZE * SIZE), bytearray(SIZE * SIZE)
for i, (s0, long, x0, y0, a, r) in enumerate(pieces):
    lo, hi = -300 if i == 0 else 0, long + (300 if i == len(pieces) - 1 else 0)
    ca, sa = math.cos(a), math.sin(a)
    if r:
        cx, cy = x0 + r * sa, y0 - r * ca
        box = (cx - r - 135, cy - r - 135, cx + r + 135, cy + r + 135)
    else:
        ends = [(x0 + q * ca, y0 + q * sa) for q in (lo, hi)]
        box = (min(e[0] for e in ends) - 175, min(e[1] for e in ends) - 175, max(e[0] for e in ends) + 175, max(e[1] for e in ends) + 175)
    for y in range(max(0, int(box[1])), min(SIZE, int(box[3]))):
        for x in range(max(0, int(box[0])), min(SIZE, int(box[2]))):
            if r:
                dx, dy = x - cx, y - cy
                d = math.hypot(dx, dy) - r
                if abs(d) > 135: continue
                s = ((a + math.pi / 2 - math.atan2(dy, dx)) % math.tau) * r
                if s > hi: continue
                down = dy * d > 0
            else:
                dx, dy = x - x0, y - y0
                s, d = dx * ca + dy * sa, dy * ca - dx * sa
                if not lo <= s <= hi or abs(d) > 175: continue
                down = d * ca > 0
            deep = abs(d) - half2(s0 + s, 1 if d >= 0 else -1)
            end = s0 + s - length2 - (ROOF_AHEAD - ROOF) + wave2[1](x) * .6
            if end > deep: deep, down = end, sa > 0
            q = y * SIZE + x
            if deep < depth[q]: depth[q], floor[q] = deep, down
rnd = random.Random(2)
near, far = facets(64, 13), facets(128, 14)
img = bytearray(SIZE * SIZE)
for y in range(SIZE):
    for x in range(SIZE):
        q = y * SIZE + x
        deep = depth[q]
        if deep < 0: continue
        if deep < 1.5: img[q] = 16 if floor[q] else 15
        else: img[q] = 1 + shade(near[(y & 63) * 64 + (x & 63)] * (.3 + .85 * max(0, 1 - deep / 30) ** 1.5), x, y, 14)
tiles, cells, n_ice = cut(img, SIZE)
(OUT / 'tiles2.bin').write_bytes(tiles); (OUT / 'map2.bin').write_bytes(cells)
back = bytes(32 + shade(far[i] * .9, i % 128, i // 128, 10) for i in range(128 * 128))
tiles, cells, _ = cut(back, 128)
(OUT / 'far_tiles2.bin').write_bytes(tiles); (OUT / 'far_map2.bin').write_bytes(cells)

foes = []
wave(60, 5, 25, 22); wave(160, 5, -25, 22, 2, WIDE)                               # left
hunter(230, 0); cannon(310, 1); cannon(425, -1)
chaser(330, -50); chaser(350, 50)
wave(360, 6, 0, 45, 3)                                                      # round the corner and down
hunter(500, 30); wave(560, 6, 20, 30, 2, SHIELD); cannon(660, 1); cannon(770, 1); cannon(845, -1)
hunter(690, -30); hunter(715, 30)
wave(790, 7, 0, 50, 3)                                                      # aslant
cannon(1010, 1); cannon(1115, -1); cannon(1195, 1)
hunter(960, 0); wave(1010, 6, -25, 25, 2, RAPID); wave(1130, 6, 25, 25, 3)
chaser(1250, -50); chaser(1265, 50); cannon(1400, 1); cannon(1480, 1)       # right
wave(1290, 8, 0, 55, 4, WIDE); hunter(1450, -40); hunter(1470, 40)
chaser(1500, -50); chaser(1520, 50)              # (never in the middle: that is where you are)
wave(1600, 7, 0, 45, 3); cannon(1905, 1); cannon(2050, 1); cannon(2210, 1); cannon(2370, 1)     # round
wave(1760, 6, -20, 25, 2, SHIELD); hunter(1870, 30); wave(1920, 6, 30, 25, 3); hunter(2030, -20); hunter(2050, 40)
wave(2090, 7, 0, 50, 3, RAPID); hunter(2230, 0); wave(2270, 8, 10, 55, 4); hunter(2400, -20); hunter(2420, 30)
wave(2500, 8, 0, 55, 4, SHIELD); chaser(2620, -55); chaser(2640, 55); hunter(2700, 0)                   # down across
cannon(2885, 1); cannon(2960, -1); wave(2730, 7, 0, 50, 3)
write_foes('enemies2.bin')
n_foes2 = len(foes)
end_x, end_y, _ = spots[-1]

# --- Level 3, the circuits: a board, corridors with square corners, chips in the way -------
# Up, right, down, right, up, aslant, left, down, and right across the corridor you flew up.
BOARD_PATH = [('go', 384), ('right', 90, 110), ('go', 140), ('right', 90, 110), ('go', 120), ('left', 90, 110), ('go', 200),
              ('left', 90, 110), ('go', 540), ('left', 45, 150), ('go', 200), ('left', 45, 150), ('go', 60), ('left', 90, 110),
              ('go', 181), ('left', 90, 110), ('go', 741)]
WALL = 88                               # from the path to the wall
CAVE3, BACK3 = 112, 108                 # the boss's: to its walls, and from the path's end to the one ahead
def lay3(x, y, a):
    out, s = [], 0
    for kind, n, *r in BOARD_PATH:
        side = {'go': 0, 'left': -1, 'right': 1}[kind]
        long = math.radians(n) * r[0] if side else n
        out.append((s, long, x, y, a, r[0] if side else 0, side))
        s += long
        x, y, a = spot(out[-1], long)
    return out, s
def spot(piece, q):
    _, _, x, y, a, r, side = piece
    if not side: return x + q * math.cos(a), y + q * math.sin(a), a
    b = a + side * q / r
    return x + side * r * (math.sin(b) - math.sin(a)), y - side * r * (math.cos(b) - math.cos(a)), b
def spots3(pieces, length):
    return [spot(p, s - p[0]) for s in range(length) for p in [next(p for p in reversed(pieces) if s >= p[0])]]
pieces, length3 = lay3(0, 0, -math.pi / 2)
length3 = int(length3)
spots = spots3(pieces, length3)
left, top = min(p[0] for p in spots) - SW // 2 - 24, min(p[1] for p in spots) - SH // 2 - 24
pieces, _ = lay3(-round(left), -round(top), -math.pi / 2)
spots = spots3(pieces, length3)
MAP3 = int(max(max(p[0] for p in spots) + SW // 2, max(p[1] for p in spots) + SH // 2) + 24) // 16 + 1
SIZE = MAP3 * 16
rows = [struct.pack('>4H', round(x), round(y), round(a / math.tau * 65536) & 65535, 0) for x, y, a in spots]
(OUT / 'path3.bin').write_bytes(b''.join(rows))
end3_x, end3_y, _ = spots[-1]
at_cross = int(pieces[-1][0])

# The board, over and over every 128 pixels. A trace's colour is one of eight in turn along
# it: the game sends them round (see pulses there), and lights run through the copper.
board = [2 + ((x * 7 + y * 13) % 11 == 0) for y in range(128) for x in range(128)]
def dot(x, y, c, wide=2):
    for j in range(wide):
        for i in range(wide): board[((y + j) & 127) * 128 + ((x + i) & 127)] = c
jog = lambda x, a, b, n: max(0, min(n, x - a)) - max(0, min(n, x - b))
for x in range(128):
    for i in range(3): dot(x, 14 + i * 6 + jog(x, 34 + i * 3, 86 - i * 3, 18), 5 + x // 4 % 8)
    for i in range(2): dot(x, 98 + i * 6 - jog(x, 70, 104, 14), 5 + (-x // 4) % 8)
for x0, y0, y1 in ((12, 42, 80), (24, 48, 72), (100, 44, 70), (112, 40, 62)):
    for y in range(y0, y1): dot(x0, y, 5 + y // 4 % 8)
    for y in (y0, y1):
        for j in range(-4, 5):
            for i in range(-4, 5):
                if i * i + j * j < 19: dot(x0 + i, y + j, 14 if i * i + j * j < 4 else 13, 1)
for x0, y0 in ((44, 58), (62, 58), (44, 70), (78, 66), (62, 70)):       # small parts
    for j in range(7):
        for i in range(13): dot(x0 + i, y0 + j, 22 if i in (0, 12) else 21 if i in (1, 11) else 19 if j == 0 else 17 if j == 6 else 18, 1)

# chips: how far along, the side (0: in the middle of the corridor), its length, how far in
CHIPS = [(150, 1, 60, 42), (265, -1, 76, 46), (610, -1, 60, 38), (850, 1, 64, 36), (1140, 0, 60, 32), (1350, 1, 90, 46),
         (1660, 0, 84, 30), (1790, 1, 60, 48), (2060, 0, 64, 32), (2560, 1, 90, 40),
         (2860, -1, 70, 46), (2965, 1, 70, 46), (3330, 0, 90, 34), (3480, 1, 80, 50)]
def chip(u, v, long, high):             # u along it, v from its wall, or from its other side
    if u < 1.5 or u >= long - 1.5: return 14
    for q in (v, high - v):
        if q < 5: return (22 if q < 2 else 21) if 2 <= u % 8 < 6 else 14
        if q < 6.5: return 20
    if u < 4 or u > long - 4: return 19
    if math.hypot(u - 10, v - high / 2) < 3: return 24
    if 18 < u < long - 10 and abs(v - high / 2) < 5 and int(v - high / 2 + 5) % 4 < 2 and int(u * .37 + int(v) // 4 * 3.1) % 3: return 23
    return 18 if (int(u) + int(v)) % 2 else 17
depth, chips = [99.0] * (SIZE * SIZE), {}
for i, (s0, long, x0, y0, a, r, side) in enumerate(pieces):
    if side: continue                   # square corners: only the straights are cut, as far as they meet
    ext = [300, BACK3]
    for k, n in ((0, i - 1), (1, i + 1)):
        if 0 <= n < len(pieces): ext[k] = (pieces[n][5] + WALL) * math.tan(pieces[n][1] / pieces[n][5] / 2)
    ca, sa = math.cos(a), math.sin(a)
    last = i == len(pieces) - 1
    ends = [(x0 + q * ca, y0 + q * sa) for q in (-ext[0], long + ext[1])]
    for y in range(max(0, int(min(e[1] for e in ends)) - 230), min(SIZE, int(max(e[1] for e in ends)) + 230)):
        for x in range(max(0, int(min(e[0] for e in ends)) - 230), min(SIZE, int(max(e[0] for e in ends)) + 230)):
            s, d = (x - x0) * ca + (y - y0) * sa, (y - y0) * ca - (x - x0) * sa
            deep = max(abs(d) - WALL, -s - ext[0], s - long - ext[1])
            if last: deep = min(deep, max(abs(d) - CAVE3, long - 130 - s, s - long - ext[1]))
            q = y * SIZE + x
            if deep < depth[q]: depth[q] = deep
            if deep >= 0: continue
            for at, sd, l, h in CHIPS:
                u, v = s0 + s - at + l / 2, d + h / 2 if not sd else WALL - d * sd
                if 0 <= u < l and 0 <= v < h: chips[q] = chip(u, v, l, h)
img = bytearray(SIZE * SIZE)
for q in range(SIZE * SIZE):
    deep = depth[q]
    if deep < 0: img[q] = chips.get(q, 0)
    elif deep < 1.5: img[q] = 16
    elif deep < 3: img[q] = 15
    elif deep < 5: img[q] = 14
    else:
        c = board[(q // SIZE & 127) * 128 + (q % SIZE & 127)]
        img[q] = c + 1 if c < 4 and deep < 12 else c if c > 4 or deep < 40 else c - 1
tiles, cells, n_board = cut(img, SIZE)
(OUT / 'tiles3.bin').write_bytes(tiles); (OUT / 'map3.bin').write_bytes(cells)
def deep_board(x, y):                   # far behind: other boards, their lights going by
    if y in (24, 25) or (y in (88, 89) and x < 64): return 40 + x // 4 % 8
    if x in (40, 41) and 26 <= y < 88: return 40 + (y - 26 + 40) // 4 % 8
    if (x % 32 == 0 or y % 32 == 0): return 34
    if (x % 32 in (1, 31) and y % 32 in (1, 31)): return 35
    if 70 <= x < 116 and 44 <= y < 78: return 35 if x in (70, 115) or y in (44, 77) else 33
    return 33 if (x + y) % 16 == 0 else 32
tiles, cells, _ = cut(bytes(deep_board(i % 128, i // 128) for i in range(128 * 128)), 128)
(OUT / 'far_tiles3.bin').write_bytes(tiles); (OUT / 'far_map3.bin').write_bytes(cells)

foes = []
wave(50, 6, 0, 45); cannon(330, 1); wave(150, 5, -30, 25, 2, RAPID); hunter(240, 30)               # up
wave(300, 6, 20, 30); hunter(400, -30); cannon(610, -1)                          # right
wave(480, 6, 0, 50, -1, SHIELD); hunter(560, -40); hunter(585, 40); cannon(830, -1)                  # down
chaser(700, -55); chaser(715, 55); wave(740, 7, 0, 45, 4); cannon(1110, 1); cannon(1180, -1)       # right
hunter(880, 0); hunter(910, 40); wave(960, 6, -30, 25, 2, WIDE); wave(1060, 6, 30, 25, 3)
cannon(1400, -1); cannon(1800, 1); chaser(1200, -55); chaser(1215, 55)       # up
wave(1230, 8, 0, 55, 4); hunter(1390, 40); wave(1450, 6, 45, 20, -1, SHIELD)
wave(1590, 6, -45, 20); hunter(1660, 0); hunter(1690, -40)
wave(1740, 6, 0, 45); cannon(2130, 1); hunter(1880, 40)                        # aslant
wave(1960, 7, 20, 40, 3, RAPID); hunter(2080, 0); hunter(2110, -40); cannon(2520, -1)               # left and down
wave(2200, 7, 0, 50, 4); chaser(2330, -55); chaser(2350, 55); hunter(2440, 30)
wave(2480, 6, -20, 40, 2, SHIELD); cannon(2800, 1); cannon(2905, -1); cannon(3020, -1)              # and across
wave(2620, 6, 25, 30, 3); hunter(2720, -40); hunter(2740, 40); wave(2820, 7, 0, 55, 3, WIDE)
chaser(2960, -55); chaser(2975, 55); hunter(3040, 0); cannon(3400, -1); cannon(3530, -1); cannon(3530, 1)
wave(3100, 7, 0, 55, 3, SHIELD); hunter(3230, -30); hunter(3255, 30); wave(3290, 7, 0, 50, 3)
write_foes('enemies3.bin')
n_foes3 = len(foes)

# --- The boss: half its hull (the chip mirrors it for the other), its guns and its core ---
HULL = [(64, 2), (42, 2), (31, 10), (13, 12), (2, 23), (4, 40), (15, 50), (28, 44), (39, 52), (64, 54)]
# level 2's: claws round its guns
HULL2 = [(64, 7), (52, 0), (38, 13), (24, 4), (6, 14), (0, 32), (10, 56), (17, 44), (31, 42), (42, 55), (64, 51)]
def hull(px, py, HULL=HULL):
    x, y = px + .5, py + .5
    inside, near_, ny = False, 99, 0
    for (ax, ay), (bx, by) in zip(HULL, HULL[1:] + HULL[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax: inside = not inside
        if ax == bx == 64: continue             # the seam in the middle
        l = math.hypot(bx - ax, by - ay)
        t = max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / l / l))
        q = math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay))
        if q < near_: near_, ny = q, (bx - ax) / l
    if not inside: return 0
    if near_ < 1: return 88
    if near_ < 3.2: return 95 if ny < -.3 else 90 if ny > .3 else 93
    if 20 <= py < 34 and 34 <= px < 52: return 88 if py % 4 < 2 else 90       # a grille
    if 26 <= py < 29 and 10 <= px < 28: return 66 if (px // 3) % 2 else 65    # lights
    if px in (30, 55) or py == 17 or (py == 38 and px < 55): return 89        # plates
    if (px in (33, 52) and py in (13, 41)) or (px == 12 and py in (20, 40)): return 95
    return 93 - shade((py - 4) / 50, px, py, 4)
sprites.append(('HULL', 64, 56, bytes(hull(x, y) for y in range(56) for x in range(64))))
def pod(px, py):
    x, y = px + .5 - 11, py + .5 - 11
    r = math.hypot(x, y)
    if r < 3: return 69 if r < 1.6 else 68
    if r < 10: return 64 if r > 9 or 3 <= r < 4 else 67 if y < -5 and r > 6 else 66 if y < 1 else 65
    if abs(x) < 5 and 0 < y < 18: return 64 if abs(x) > 4 or y > 17 or 13 < y < 14 else 66 if x < -1 else 65
    return 0
sprites.append(('POD', 22, 30, bytes(pod(x, y) for y in range(30) for x in range(22))))
def core(px, py, shut):
    x, y = px + .5 - 15, py + .5 - 15
    r = math.hypot(x, y)
    if r > 15: return 0
    if r > 14: return 88
    if r > 10.5: return 95 if y < -6 else 92 if y < 5 else 90
    if r > 9.5: return 88
    if shut: return 88 if py % 5 == 0 else 93 if py % 5 == 1 else 91
    return 56 + min(3, int((1 - math.hypot(x + 2, y + 2) / 12.5) * 5))
sprites.append(('CORE', 30, 30, bytes(core(x, y, False) for y in range(30) for x in range(30))))
sprites.append(('SHUT', 30, 30, bytes(core(x, y, True) for y in range(30) for x in range(30))))
sprites.append(('HULL2', 64, 56, bytes(hull(x, y, HULL2) for y in range(56) for x in range(64))))

rom = re.findall(r'dc\.b\s+(\S+)', (OUT.parents[3] / 'rom/font8x8.s').read_text())
EN = {'.': 0, 'd': 56, 'm': 57, 'l': 58, 'w': 59, 'r': 64, 'o': 67}
mirrored('CARRIER', DRONE_ART)
def capsule(ch, colour):
    bits = [int(b[1:], 16) for b in rom[ord(ch)].split(',')]
    def f(px, py):
        r = math.hypot(px + .5 - 9, py + .5 - 9)
        if r > 9: return 0
        if r > 8: return 48
        if r > 6.6: return 51 if py < 6 else colour
        return colour + 2 if 5 <= px < 13 and 5 <= py < 13 and bits[py - 5] >> (12 - px) & 1 else 48
    return bytes(f(x, y) for y in range(18) for x in range(18))
for name, ch, colour in (('WIDE', 'W', 60), ('RAPID', 'R', 56), ('SHLD', 'S', 72)): sprites.append((name, 18, 18, capsule(ch, colour)))
def bubble(px, py):                      # round the ship: thin, and only every other pixel inside
    x, y = px + .5 - 23, py + .5 - 23
    r = math.hypot(x, y)
    if r > 23 or r < 19: return 0
    if r > 21.5: return 62 if x + y < 0 else 61
    return 60 if (px + py) % 2 else 0
sprites.append(('BUBBLE', 46, 46, bytes(bubble(x, y) for y in range(46) for x in range(46))))

# Level 3's: packets, darts and diodes, and a processor for a boss
def packet(d):
    def f(x, y):
        m, n = max(abs(x), abs(y)), abs(x) + abs(y)
        if n > 1.5: return 0
        if n > 1.32 or m > .88: return d['d']
        if m < .42: return d['o'] if m < .15 else d['r'] if m < .3 else d['d']
        return d['w'] if y < -.6 else d['l'] if y < .1 else d['m']
    return f
VIOLET = {'d': 64, 'm': 65, 'l': 66, 'w': 67, 'r': 68, 'o': 69}
shape('PACKET', 15, 15, packet(VIOLET))
shape('PACKETG', 15, 15, packet({'d': 56, 'm': 57, 'l': 58, 'w': 59, 'r': 64, 'o': 67}))
def dart(x, y):
    edge = (1 - x) / 2 - abs(y)
    if edge < 0 or x < -.45 and abs(y) < (-.45 - x) * 1.3: return 0
    if edge < .12 or x < -.45 and abs(y) < (-.45 - x) * 1.3 + .14: return 64
    if abs(y) < .16: return 69 if x > .1 else 68
    return 67 if edge < .26 else 66 if y < 0 else 65
shape('DART', 24, 15, dart)
def diode(x, y):
    if x < -.55: return 0 if abs(y) > .95 else 22 if abs(y) > .7 or x < -.8 else 21
    if abs(y) < .62 and x < .35: return 64 if abs(y) > .48 or x > .22 else 67 if -.1 < x < .08 else 66 if y < 0 else 65
    if abs(y) < .24: return 68 if x > .7 else 64 if abs(y) > .14 else 67
    return 0
shape('DIODE', 16, 15, diode)
def processor(px, py):
    if px < 8 or py < 7 or py >= 49:            # its legs
        along = py if px < 8 else px
        if px < 8 and (py < 8 or py >= 48) or along % 8 >= 5: return 0
        return 88 if along % 8 in (0, 4) else 95 if min(px, py, 55 - py) < 3 else 94
    if px == 8 or py in (7, 48): return 88
    if px == 9 or py == 8: return 92
    if py in (46, 47): return 89
    if 22 <= px and 13 <= py < 43:              # the lid
        if px == 22 or py == 13: return 93
        if py == 42: return 89
        return 92 if (px + py) % 24 < 3 else 91
    if 12 <= px < 19 and py % 6 < 2: return 68 if py % 12 < 6 else 94         # lights
    return 90
sprites.append(('HULL3', 64, 56, bytes(processor(x, y) for y in range(56) for x in range(64))))

blob, equs = b'', []
for name, w, h, data in sprites:
    equs += [(name + '_AT', len(blob)), (name + '_W', w), (name + '_H', h)]
    blob += data
(OUT / 'sprites.bin').write_bytes(blob)

# --- Letters: the ROM's 8 x 8 font, space to Z, on 9 x 9 with a shadow, light to gold ---
rom = re.findall(r'dc\.b\s+(\S+)', (OUT.parents[3] / 'rom/font8x8.s').read_text())
font = bytearray()
for code in range(32, 91):
    bits = [int(b[1:], 16) for b in rom[code].split(',')]
    on = lambda x, y: 0 <= x < 8 and 0 <= y < 8 and bits[y] >> (7 - x) & 1
    font += bytes(80 + (y > 2) + (y > 4) if on(x, y) else 83 if on(x - 1, y - 1) else 0 for y in range(9) for x in range(9))
(OUT / 'font.bin').write_bytes(font)

# The same letters as 8 x 8 tiles on a panel that lets the rock through, for the operator's
# menu: tile 0 is nothing, then space to Z, and space to Z again for the line chosen
tiles = bytearray(64)
for top in (85, 80):
    for code in range(32, 91):
        bits = [int(b[1:], 16) for b in rom[code].split(',')]
        tiles += bytes(top + (y > 2) + (y > 4) if bits[y] >> (7 - x) & 1 else 84 for y in range(8) for x in range(8))
(OUT / 'menu_font.bin').write_bytes(tiles)

# --- The title's letters: strokes as wide as WIDE, chrome: a sky, a horizon and the ground ---
LOGO_W, LOGO_H, WIDE = 44, 52, 5.2
arc = lambda cx, cy, rx, ry, a, b: [(cx + rx * math.cos(math.radians(a + (b - a) * i / 10)), cy + ry * math.sin(math.radians(a + (b - a) * i / 10))) for i in range(11)]
BOWL = [(9, 8), (19, 8)] + arc(19, 18, 11, 10, -90, 90) + [(9, 28)]
LETTERS = {
    'U': [[(9, 8), (9, 31)] + arc(20, 31, 11, 12, 180, 0) + [(31, 8)]],
    'P': [[(9, 43), (9, 8)], BOWL],
    'D': [[(9, 8), (9, 43), (17, 43)] + arc(17, 25.5, 14, 17.5, 90, -90) + [(9, 8)]],
    'R': [[(9, 43), (9, 8)], BOWL, [(19, 28), (31, 43)]],
    'A': [[(8, 43), (20, 8), (32, 43)], [(13, 32), (27, 32)]],
    'F': [[(9, 43), (9, 8), (31, 8)], [(9, 25), (26, 25)]],
    'T': [[(20, 43), (20, 8)], [(7, 8), (33, 8)]],
}
def letter(ch):
    def far_from(x, y):
        x += (y - 26) * .16                     # leaning forwards
        best = 99
        for line in LETTERS[ch]:
            for (ax, ay), (bx, by) in zip(line, line[1:]):
                l = (bx - ax) ** 2 + (by - ay) ** 2
                q = max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / l)) if l else 0
                best = min(best, math.hypot(x - ax - q * (bx - ax), y - ay - q * (by - ay)))
        return best
    out = bytearray()
    for py in range(LOGO_H):
        for px in range(LOGO_W):
            x, y = px + .5 - 2, py + .5
            d = far_from(x, y)
            if d < WIDE - 1.4: c = 100 + shade((y - 3) / 23, px, py, 7) if y < 27 else 107 + shade((y - 27) / 21, px, py, 7)
            elif d < WIDE: c = 114               # a bright rim
            elif d < WIDE + 1.6 or far_from(x - 2, y - 2) < WIDE + 1: c = 115
            else: c = 0
            out.append(c)
    return bytes(out)
(OUT / 'logo.bin').write_bytes(b''.join(letter(c) for c in 'UPDRAFT'))

# --- Palette ---
pal = [0] * 256
def ramp(at, n, stops):
    for i in range(n):
        t = i / (n - 1) * (len(stops) - 1); k = min(int(t), len(stops) - 2)
        a, b = stops[k], stops[k + 1]
        pal[at + i] = 0xFF000000 | sum(round((a >> s & 255) + ((b >> s & 255) - (a >> s & 255)) * (t - k)) << s for s in (16, 8, 0))
ramp(1, 14, [0x0B0711, 0x2A1626, 0x6A3430, 0xB0683C, 0xE8AE62])
pal[15], pal[16] = 0xFFC98A50, 0xFFFFE0A0
ramp(32, 10, [0x04060F, 0x0A1428, 0x14304A])
for i, c in enumerate([0x1C2438, 0x5C6C88, 0xA4B4CC, 0xF4F8FF, 0xE04030, 0x186088, 0x60D8F8, 0xFF9030]): pal[48 + i] = 0xFF000000 | c
ramp(56, 4, [0xC02818, 0xFF7820, 0xFFD050, 0xFFFFE0])
ramp(60, 4, [0x1868D0, 0x30C0FF, 0xA0F4FF, 0xFFFFFF])
for i, c in enumerate([0x10301C, 0x2E7A38, 0x7CCB48, 0xE4FFB0, 0xE02838, 0xFFB050]): pal[64 + i] = 0xFF000000 | c
ramp(72, 4, [0xB01890, 0xFF50C0, 0xFFB0E8, 0xFFFFFF])
pal[84] = 0xD0060A1A                     # (its alpha: the panel)
ramp(85, 3, [0xE8F4FF, 0x88B0D8])
ramp(100, 7, [0x1838A0, 0x4898F0, 0xF0FCFF])
ramp(107, 7, [0x401008, 0xC04818, 0xFFB838, 0xFFF8C0])
pal[114], pal[115] = 0xFFFFF4D8, 0xFF080410
ramp(88, 8, [0x0C0A18, 0x3A3458, 0x7A7498, 0xD8D4F0])
for i, c in enumerate([0xFFFFFF, 0xFFE8A0, 0xFFB040, 0x100810]): pal[80 + i] = 0xFF000000 | c
(OUT / 'palette.bin').write_bytes(struct.pack('>256I', *pal))
ramp(1, 14, [0x050A1A, 0x10284A, 0x286A92, 0x74C0D8, 0xDCFAFF])      # level 2: ice, violet far behind,
pal[15], pal[16] = 0xFF88C8E8, 0xFFFFFFFF
ramp(32, 10, [0x07050F, 0x160E30, 0x32205A])
ramp(88, 8, [0x14080C, 0x54242C, 0xA85848, 0xF8D8B0])                # and a boss of rust
(OUT / 'palette2.bin').write_bytes(struct.pack('>256I', *pal))
# level 3: a green board and gold, the traces' lights at 5 and 40, violet enemies
for i, c in enumerate([0x020E0C, 0x05201A, 0x083026, 0x0C4838, 0x0C5A40, 0x0C5A40, 0x0C5A40, 0x0C5A40, 0x149060, 0x40F090, 0xE8FFE0, 0x149060,
                       0xD0B050, 0x010605, 0xA06018, 0xFFD868, 0x0A0A10, 0x16161E, 0x34343F, 0x50505E, 0x8890A0, 0xE8F0F8, 0xB8B8C4, 0xFF3828]): pal[1 + i] = 0xFF000000 | c
for i, c in enumerate([0x05030E, 0x0B0820, 0x181038, 0x30206C]): pal[32 + i] = 0xFF000000 | c
for i, c in enumerate([0x241858, 0x241858, 0x241858, 0x241858, 0x382070, 0x8030A0, 0xD850C0, 0x482478]): pal[40 + i] = 0xFF000000 | c
for i, c in enumerate([0x180C38, 0x5830B8, 0x9C78F8, 0xF0E8FF, 0x58F038, 0xF0FFC0]): pal[64 + i] = 0xFF000000 | c
for i, c in enumerate([0x08080C, 0x1C1C28, 0x2A2A38, 0x68707F, 0xA0A8B8, 0xE8F0F8, 0xC88820, 0xFFE070]): pal[88 + i] = 0xFF000000 | c
(OUT / 'palette3.bin').write_bytes(struct.pack('>256I', *pal))
(OUT / 'sine.bin').write_bytes(struct.pack('>1024h', *(round(16384 * math.sin(i / 1024 * math.tau)) for i in range(1024))))
(OUT / 'assets.i').write_text('; Made by make_assets.py\n' + ''.join(f'{n:<15} equ     {v}\n' for n, v in
    [('PATH_LEN', length), ('AT_BEND', RIGHT - 120), ('AT_SHAFT', int(RIGHT + BEND)), ('AT_BOSS', length - 100), ('MAP_SIZE', MAP), ('FAR_SIZE', 8), ('COMES', COMES), ('CAVE_X', XV), ('LOGO_W', LOGO_W), ('LOGO_H', LOGO_H),
     ('PATH2_LEN', length2), ('MAP2_SIZE', MAP2), ('AT_LOOP', at_loop - 120), ('AT_BOSS2', length2 - 100),
     ('ICE_X', round(end_x)), ('ICE_Y', round(end_y) + ROOF_AHEAD),
     ('PATH3_LEN', length3), ('MAP3_SIZE', MAP3), ('AT_CROSS', at_cross - 60), ('AT_BOSS3', length3 - 100),
     ('CHIP_X', round(end3_x) + BACK3 + ROOF), ('CHIP_Y', round(end3_y))] + equs))
print(f'{length} frames of path, {n_near} rock tiles')
print(f'level 2: {length2} frames, the loop at {at_loop}, {MAP2} tiles across, {n_ice} ice tiles, {n_foes2} enemies')
print(f'level 3: {length3} frames, the crossing after {at_cross}, {MAP3} tiles across, {n_board} board tiles, {n_foes3} enemies')
