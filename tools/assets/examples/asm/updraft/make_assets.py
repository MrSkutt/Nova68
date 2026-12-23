#!/usr/bin/env python3
"""Updraft's data: the path the camera flies, the tunnel round it, the ship, the enemies, and assets.i.

The path is laid out from the pieces in PATH below; the rock is drawn round it pixel by
pixel and cut into 16 x 16 tiles, equal ones kept once. A pixel of rock is a pixel that
stops you, so the picture is the collision map as well.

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
mirrored('DRONE', """
......dddd......
...d.dmmmmd.d...
..dmdmllllmdmd..
...dmllwwllmd...
..dmllddddllmd..
.dmlldrrrrdllmd.
.dmlwdroordlwmd.
ddmlwdrwwrdlwmdd
""")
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

# --- The enemies: a row each, in the order they come ---
# w: the camera's frame it comes, its kind, its place across the path (pixels), how far it
# swings, frames until it shoots (0 = never), x, y and angle (the cannons', on the rock)
DRONE, HUNTER, TURRET = 0, 1, 2
COMES = 230                             # how far ahead of the screen's middle they come
foes = []
def wave(at, n, across, swing, shooter=-1):
    for i in range(n): foes.append((at + i * 13, DRONE, across, swing, 45 if i == shooter else 0, 0, 0, 0))
def hunter(at, across): foes.append((at, HUNTER, across, 0, 0, 0, 0, 0))
def cannon(s, side):
    x, y, a, _ = struct.unpack('>4H', rows[s])
    t = a / 65536 * math.tau
    vx, vy = -math.sin(t) * side, math.cos(t) * side
    d = 0
    while not img[round(y + vy * d) * SIZE + round(x + vx * d)]: d += 1
    d -= 5
    foes.append((max(0, s - COMES), TURRET, 0, 0, 40, round(x + vx * d), round(y + vy * d), (a - side * 16384) & 65535))
wave(60, 5, -25, 22)
wave(170, 5, 25, 22, 2)
cannon(395, -1); cannon(520, 1); cannon(645, -1); cannon(765, 1)
hunter(330, -30); hunter(365, 30)
wave(470, 6, 0, 45, 3)
hunter(600, 0)
wave(700, 6, -20, 25, 2)                # these come round the bend
wave(830, 6, 20, 30, 3)
cannon(930, 1); cannon(1130, -1); cannon(1180, 1); cannon(1310, -1); cannon(1440, 1)
hunter(1010, -40); hunter(1030, 40)
wave(1100, 7, 0, 55, 3)
wave(1260, 5, -40, 20, 2); wave(1266, 5, 40, 20, 3)
hunter(1390, 0); hunter(1420, -40); hunter(1450, 40)
cannon(1580, -1); cannon(1690, 1); cannon(1830, -1); cannon(1840, 1)
wave(1530, 8, 0, 55, 4)
hunter(1650, -20); hunter(1665, 20)
foes.sort()
(OUT / 'enemies.bin').write_bytes(b''.join(struct.pack('>HHhhHHHH', *f) for f in foes) + b'\xff\xff' + bytes(14))

# --- The boss: half its hull (the chip mirrors it for the other), its guns and its core ---
HULL = [(64, 2), (42, 2), (31, 10), (13, 12), (2, 23), (4, 40), (15, 50), (28, 44), (39, 52), (64, 54)]
def hull(px, py):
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
(OUT / 'sine.bin').write_bytes(struct.pack('>1024h', *(round(16384 * math.sin(i / 1024 * math.tau)) for i in range(1024))))
(OUT / 'assets.i').write_text('; Made by make_assets.py\n' + ''.join(f'{n:<15} equ     {v}\n' for n, v in
    [('PATH_LEN', length), ('AT_BEND', RIGHT - 120), ('AT_SHAFT', int(RIGHT + BEND)), ('AT_BOSS', length - 100), ('MAP_SIZE', MAP), ('FAR_SIZE', 8), ('COMES', COMES), ('CAVE_X', XV), ('LOGO_W', LOGO_W), ('LOGO_H', LOGO_H)] + equs))
print(f'{length} frames of path, {n_near} rock tiles, {len(foes)} enemies')
