#!/usr/bin/env python3
"""Draws the pictures of Eclipse, NovaOS's game of suns and moons:  python3 tools/assets/system/make_eclipse.py [preview-folder]

    apps/eclipse_sky.bin     the window, 400 × 268: a nebula, a planet's edge, the board and the panel's glass
    apps/eclipse_discs.bin   a sun turning into a moon, 13 pictures of 26 × 26: the moon slides over the sun,
                             the eclipse is whole (its corona, then its last bead of light), and the moon lights up
    apps/eclipse_digits.bin  0–9 for the score, 12 × 16 each, in gold and then in silver
    apps/eclipse_icon.bin    its icon, 32 × 32

A byte a pixel in NovaOS's palette: 0 see-through, 76–255 its colour cube (6 reds × 6 greens × 5 blues).
"""
import math, os, random, struct, sys, zlib
previews = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else None
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'HD', 'system', 'apps'))

W, H = 400, 268
BX, BY, CELL = 14, 14, 30                       # the board: its place, a cell's side
PX, PW = 270, 116                               # the panel: its x, its width
BOXES = [(14, 50), (70, 50)]                    # its glass: the two scores …
BUTTONS = [(192, 18), (214, 18), (236, 18)]     # … and the buttons (y, height each)

def cube_rgb(c):
    c -= 76
    return (c // 30 * 51, c // 5 % 6 * 51, round(c % 5 * 63.75))
def near(v, n): return max(0, min(n - 1, int(v * (n - 1) / 255 + 0.5)))
def cube(rgb): return 76 + near(rgb[0], 6) * 30 + near(rgb[1], 6) * 5 + near(rgb[2], 5)
def mix(a, b, t): return tuple(x + (y - x) * t for x, y in zip(a, b))
def add(a, b, t=1.0): return tuple(x + y * t for x, y in zip(a, b))
def clamp(v, a=0.0, b=1.0): return max(a, min(b, v))
def smooth(a, b, v):
    t = clamp((v - a) / (b - a))
    return t * t * (3 - 2 * t)

# ── Noise ────────────────────────────────────────────────────────────────────────
def lattice(ix, iy, seed):
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535
def noise(x, y, seed):
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = lattice(ix, iy, seed) * (1 - fx) + lattice(ix + 1, iy, seed) * fx
    b = lattice(ix, iy + 1, seed) * (1 - fx) + lattice(ix + 1, iy + 1, seed) * fx
    return a * (1 - fy) + b * fy
def clouds(x, y, seed, octaves=5):
    v, a = 0.0, 0.5
    for o in range(octaves):
        v += a * noise(x, y, seed + o)
        x, y, a = x * 2.03 + 17, y * 2.03 + 31, a / 2
    return v

# ── The sky ──────────────────────────────────────────────────────────────────────
def sky():
    rnd = random.Random(68)
    p = [[(0.0, 0.0, 0.0)] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            c = (6, 6, 26 + 14 * y / H)
            warp = clouds(x / 90, y / 90, 5)
            n = clouds(x / 70 + warp * 2, y / 70 + warp, 11)
            m = clouds(x / 110 - warp, y / 80 + warp * 2, 47)
            band = math.exp(-((y - 60 - (W - x) * 0.32) / 95) ** 2)     # (across the window, the board over its middle)
            c = add(c, (150, 36, 150), smooth(0.42, 0.82, n) * band)
            c = add(c, (20, 90, 170), smooth(0.44, 0.85, m) * (0.35 + 0.65 * band))
            c = add(c, (190, 120, 70), smooth(0.62, 0.9, n * m * 1.9) * band * 0.7)
            p[y][x] = c
    for _ in range(420):                                                # the stars, faint …
        x, y, v = rnd.randrange(W), rnd.randrange(H), rnd.random()
        p[y][x] = add(p[y][x], rnd.choice([(200, 210, 255), (255, 235, 200), (190, 220, 255)]), 0.25 + 0.75 * v * v)
    for x, y, big in [(262, 40, 1), (392, 8, 1), (258, 132, 0), (394, 136, 0), (263, 181, 0), (6, 60, 0), (300, 134, 0), (7, 200, 1),
                      (120, 7, 0), (222, 6, 1), (330, 6, 0), (372, 184, 1), (393, 66, 0), (276, 187, 0)]:
        for d in range(-3 - big, 4 + big):                              # … and near, with a cross of light
            v = 0.85 * (1 - abs(d) / (4 + big)) ** 2
            for xx, yy in ((x + d, y), (x, y + d)):
                if 0 <= xx < W and 0 <= yy < H: p[yy][xx] = add(p[yy][xx], (190, 215, 255), v)
        p[y][x] = (255, 255, 255)
    cx, cy, r = 318, 452, 232                                           # a planet's edge, low at the right: its
    for y in range(190, H):                                             # air lit, its clouds in the dusk
        for x in range(W):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            lit = clamp(0.35 + (x - 170) / 260)
            if d < r:
                h = math.sqrt(max(0.0, r * r - d * d)) / r
                n = clouds(x / 26 + 3, y / 9, 71)
                c = mix((8, 22, 60), (40, 120, 190), clamp(n * 1.5 - 0.35) * lit)
                c = mix(c, (225, 235, 255), smooth(0.56, 0.8, n) * lit * 0.8)
                p[y][x] = mix(add(c, (70, 150, 255), (1 - h) ** 3 * lit), c, 0.35)
            else:
                p[y][x] = add(p[y][x], (60, 150, 255), math.exp(-(d - r) / 5) * 0.9 * lit)
    return p

def glass(p, x0, y0, w, h, dark, tint, edge, r=3):
    """A pane of dark glass, its edge lit, its corners round."""
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            dx, dy = max(x0 + r - x - 0.5, 0, x + 0.5 - (x0 + w - r)), max(y0 + r - y - 0.5, 0, y + 0.5 - (y0 + h - r))
            d = math.hypot(dx, dy)
            if d > r: continue
            rim = x in (x0, x0 + w - 1) or y in (y0, y0 + h - 1) or d > r - 1
            p[y][x] = edge if rim else add(tuple(v * dark for v in p[y][x]), tint)

def board(p):
    n = CELL * 8
    for y in range(BY - 7, BY + n + 7):                                 # light round it
        for x in range(BX - 7, BX + n + 7):
            d = math.hypot(max(BX - 2 - x, 0, x - BX - n - 1), max(BY - 2 - y, 0, y - BY - n - 1))
            if d: p[y][x] = add(p[y][x], (30, 90, 190), 0.55 * clamp(1 - d / 6) ** 2)
    for y in range(BY - 2, BY + n + 2):
        for x in range(BX - 2, BX + n + 2):
            i, j = x - BX, y - BY
            if not (0 <= i < n and 0 <= j < n):
                p[y][x] = (102, 153, 255) if i in (-2, n + 1) or j in (-2, n + 1) else (0, 0, 64)
                continue
            c = tuple(v * 0.31 for v in p[y][x])
            if (i // CELL + j // CELL) % 2: c = add(c, (5, 9, 30))
            if i % CELL == 0 or j % CELL == 0: c = (51, 51, 128)
            p[y][x] = c
    for i in (2, 6):
        for j in (2, 6):
            for a, b in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)): p[BY + j * CELL + b][BX + i * CELL + a] = (102, 153, 255)

def dithered(p):
    """In the cube's colours, what is lost given to the pixels near (Floyd and Steinberg's), the lines left clean."""
    w, h = len(p[0]), len(p)
    err = [[(0.0, 0.0, 0.0)] * (w + 2) for _ in range(h + 1)]
    out = bytearray()
    for y in range(h):
        for x in range(w):
            clean = all(abs(a - b) < 1 for a, b in zip(p[y][x], cube_rgb(cube(p[y][x]))))
            want = p[y][x] if clean else tuple(clamp(a + b, 0, 255) for a, b in zip(p[y][x], err[y][x + 1]))
            c = cube(want)
            out.append(c)
            if clean: continue
            e = tuple((a - b) * 0.85 for a, b in zip(want, cube_rgb(c)))
            err[y][x + 2] = add(err[y][x + 2], e, 7 / 16)
            err[y + 1][x] = add(err[y + 1][x], e, 3 / 16)
            err[y + 1][x + 1] = add(err[y + 1][x + 1], e, 5 / 16)
            err[y + 1][x + 2] = add(err[y + 1][x + 2], e, 1 / 16)
    return bytes(out)

# ── A sun, the moon before it, the moon lit ──────────────────────────────────────
D = 26                                          # a picture's side …
FRAMES = 13                                     # … and how many: 0 the sun, 12 the moon
R = 11.2
CRATERS = [(-4.2, -3.2, 2.6), (3.6, -5.2, 1.7), (2.6, 2.8, 3.0), (-5.0, 4.0, 1.9), (6.6, 1.0, 1.3), (-0.8, 7.2, 1.6), (-0.6, -7.6, 1.2)]

def sun_at(x, y):
    d = math.hypot(x, y) / R
    n = clouds(x / 3 + 9, y / 3 + 4, 23, 3)
    c = mix((255, 250, 170), (255, 204, 40), smooth(0.0, 0.75, d + (n - 0.45) * 0.5))
    c = mix(c, (255, 128, 0), smooth(0.62, 1.0, d))
    return mix(c, (204, 60, 0), smooth(0.9, 1.0, d))

def moon_at(x, y, lit):
    """The moon's face at x, y; lit from the left, 0 none of it … 1 all."""
    h = math.sqrt(max(0.0, 1 - (x * x + y * y) / (R * R)))
    c = 0.80 + 0.2 * h - 0.012 * (x + y) + (clouds(x / 4 + 40, y / 4 + 2, 31, 3) - 0.45) * 0.35
    for cx, cy, r in CRATERS:
        d = math.hypot(x - cx, y - cy) / r
        if d < 1: c -= 0.20 * (1 - d * d * 0.5) + 0.05 * (cx - x + cy - y) / r
        elif d < 1.35: c += 0.07
    c = mix((58, 80, 140), (232, 240, 255), clamp(c))
    if lit >= 1: return c
    half = R * math.sqrt(max(0.0, 1 - (y / R) ** 2))
    edge = half * (2 * lit - 1)                                         # where the night begins, on this line
    return mix(c, (14, 16, 50), smooth(edge - 2.2, edge + 1.0, x))

def disc_at(f, x, y):
    """Picture f at x, y from its middle → its colour, how much of it."""
    d = math.hypot(x, y)
    if f <= 4:                                                          # the sun, a dark moon coming over it
        if d > R: return ((204, 60, 0), 0.0)
        off = (99, 15.5, 10.0, 5.6, 2.2)[f]
        if math.hypot(x - off, y + off * 0.25) < R + 0.2: return ((14, 16, 40), 1.0)
        return (sun_at(x, y), 1.0)
    if f in (5, 6):                                                     # whole: its corona (then a last bead of light)
        if d < R - 1.2: c, a = (10, 12, 34), 1.0
        else:
            ray = 0.75 + 0.25 * math.cos(math.atan2(y, x) * 6 + f)
            a = clamp((R + 2.4 * ray - d) / 2.0)
            c = mix((255, 250, 220), (255, 170, 60), smooth(R - 1, R + 2.2, d))
        if f == 6:
            b = math.hypot(x + R * 0.86, y + R * 0.36)
            if b < 3.4: c, a = mix((255, 255, 255), c, smooth(1.0, 3.4, b)), max(a, smooth(3.4, 2.0, b) if b > 2 else 1.0)
        return (c, a)
    if d > R: return ((58, 80, 140), 0.0)
    return (moon_at(x, y, {7: 0.12, 8: 0.32, 9: 0.55, 10: 0.76, 11: 0.92, 12: 1.0}[f]), 1.0)

def shrunk(at, w, h, n=6, over=(8, 8, 34)):
    """at(x, y) from the middle, w × h, n × n points a pixel: what is half there mixed with the night behind."""
    out = bytearray()
    for y in range(h):
        for x in range(w):
            r = g = b = a = 0.0
            for j in range(n):
                for i in range(n):
                    c, v = at(x + (i + 0.5) / n - w / 2, y + (j + 0.5) / n - h / 2)
                    r += c[0] * v; g += c[1] * v; b += c[2] * v; a += v
            t = a / (n * n)
            if t < 0.2: out.append(0); continue
            out.append(cube(mix(over, (r / a, g / a, b / a), t)))
    return bytes(out)

# ── The score's digits ───────────────────────────────────────────────────────────
DIGITS = ["01110 10001 10011 10101 11001 10001 01110", "00100 01100 00100 00100 00100 00100 01110", "01110 10001 00001 00110 01000 10000 11111",
          "11110 00001 00001 01110 00001 00001 11110", "00010 00110 01010 10010 11111 00010 00010", "11111 10000 11110 00001 00001 10001 01110",
          "00110 01000 10000 11110 10001 10001 01110", "11111 00001 00010 00100 01000 01000 01000", "01110 10001 10001 01110 10001 10001 01110",
          "01110 10001 10001 01111 00001 00010 01100"]
def digits():
    out = bytearray()
    for top, foot in (((255, 250, 190), (255, 140, 0)), ((255, 255, 255), (110, 140, 210))):
        for d in DIGITS:
            rows = d.split()
            on = lambda x, y: 0 <= x < 10 and 0 <= y < 14 and rows[y // 2][x // 2] == '1'
            for y in range(16):
                for x in range(12):
                    if on(x - 1, y - 1): out.append(cube(mix(top, foot, (y - 1) / 13)))
                    elif any(on(x - 1 + i, y - 1 + j) for i in (-1, 0, 1) for j in (-1, 0, 1)): out.append(76)
                    else: out.append(0)
    return bytes(out)

def icon():
    """A sun with the moon coming over it, in a night sky."""
    def at(x, y):
        dx, dy = max(abs(x) - 11, 0), max(abs(y) - 11, 0)
        if math.hypot(dx, dy) > 3: return ((0, 0, 0), 0.0)
        s = math.hypot(x + 2.5, y - 2.5)
        m = math.hypot(x - 3.4, y + 3.0)
        if m < 7.6:
            c = moon_at((x - 3.4) * R / 7.6, (y + 3.0) * R / 7.6, 1.0)
            return (mix(c, (14, 16, 50), smooth(4, -5, (x - 3.4) - (y + 3.0)) * 0.0 + smooth(3.0, -4.0, (x - 3.4) - (y + 3.0)) * 0.55), 1.0)
        if s < 8.6: return (sun_at((x + 2.5) * R / 8.6, (y - 2.5) * R / 8.6), 1.0)
        c = mix((10, 10, 44), (40, 24, 90), clamp((y + 14) / 28))
        return (add(c, (255, 150, 40), 0.6 * math.exp(-(s - 8.6) / 2.2)), 1.0)
    p = bytearray(shrunk(at, 32, 32, 6, (0, 0, 0)))
    for x, y in ((6, 6), (10, 4), (5, 13), (27, 25), (23, 28), (28, 18)): p[y * 32 + x] = 255
    return bytes(p)

def png(name, w, h, pixels, zoom=1):
    rows = b''
    for y in range(h):
        row = b''.join(bytes(cube_rgb(c) if c else (40, 60, 40)) * zoom for c in pixels[y * w:(y + 1) * w])
        rows += (b'\0' + row) * zoom
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    with open(os.path.join(previews, name), 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w * zoom, h * zoom, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))

p = sky()
board(p)
for y, h in BOXES: glass(p, PX, y, PW, h, 0.35, (8, 10, 34), (51, 102, 191))
for y, h in BUTTONS: glass(p, PX, y, PW, h, 0.35, (10, 16, 50), (102, 153, 255))
made = {'sky': dithered(p), 'discs': b''.join(shrunk(lambda x, y: disc_at(f, x, y), D, D) for f in range(FRAMES)),
        'digits': digits(), 'icon': icon()}
for name, data in made.items():
    with open(f'eclipse_{name}.bin', 'wb') as f: f.write(data)
    print(f'eclipse_{name}.bin', len(data))
if previews:
    png('sky.png', W, H, made['sky'], 2)
    strip = bytearray()
    for y in range(D):
        for f in range(FRAMES): strip += made['discs'][f * D * D + y * D:(f * D * D) + (y + 1) * D]
    png('discs.png', D * FRAMES, D, bytes(strip), 4)
    strip = bytearray()
    for v in range(2):
        for y in range(16):
            for d in range(10): strip += made['digits'][(v * 10 + d) * 192 + y * 12:(v * 10 + d) * 192 + (y + 1) * 12]
    png('digits.png', 120, 32, bytes(strip), 4)
    png('icon.png', 32, 32, made['icon'], 6)
