#!/usr/bin/env python3
"""Draws Neon Drive's pictures and lays out its road:  python3 tools/assets/examples/asm/neondrive/make_assets.py [preview-folder]

    palette.bin    256 colours ($AARRGGBB); 1–5 are the road's, which the line list sets line by line
    sky.bin        the sky and the far ground, 1024 × 180 bytes, the same every 512 pixels across
    fog.bin        the road's five colours for 32 distances × the two stripes × a grid line or not
    sprites.bin    every sprite's pixels, each starting on a long
    font.bin       the little font, 7 × 9 a character; fontmap.bin: ASCII 32–127 → its character
    track.bin      each segment of the road: its curve (word, 1/16 units) and height (long)
    objects.bin    what stands by the road: segment, kind, x, flags; segfirst.bin: each segment's first
    assets.i       their sizes, the colours' numbers and the sprites' places, for the assembler

All drawn here, pixel by pixel, in the colours of a synthwave evening.
"""
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'neondrive'))  # writes beside its data, in HD/examples/asm/neondrive
import math, random, struct, sys, zlib

random.seed(1988)

# ── The palette ──────────────────────────────────────────────────────────────────
PAL = [(0, 0, 0, 0)] * 256
NAME = {}
_next = [96]
def col(name, rgb, alpha=255, index=None):
    if index is None:
        index = _next[0]
        _next[0] += 1
    PAL[index] = (*rgb, alpha)
    NAME[name] = index
    return index
def rgb(name): return PAL[NAME[name]][:3]
def mix(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))

# 1–5: the road, the line list writes them on every line (see fog.bin)
ROAD, RUMBLE, LANE, GROUND, GRID = 1, 2, 3, 4, 5
# the road's colours near, for the two stripes, and the haze they fade into
NEAR = {
    'road':   [(26, 18, 44), (32, 22, 54)],
    'rumble': [(255, 44, 170), (236, 236, 255)],
    'lane':   [(210, 244, 255), None],          # None: the road's colour (the dashes' gaps)
    'ground': [(36, 8, 60), (30, 6, 52)],
    'grid':   [(0, 210, 255), (0, 210, 255)],
}
HAZE = (70, 14, 86)
for i, k in enumerate(('road', 'rumble', 'lane', 'ground', 'grid'), 1):
    col(k, NEAR[k][0], index=i)

# 8–55: the sky, from the night at the top to the sunset at the horizon
HORIZON = 80
SKY_STOPS = [(0, (8, 4, 30)), (28, (34, 8, 72)), (50, (96, 16, 118)), (64, (186, 36, 128)),
             (74, (246, 76, 112)), (80, (255, 140, 96))]
def sky_colour(t):            # t = 0 at the top, 80 at the horizon
    for (y0, c0), (y1, c1) in zip(SKY_STOPS, SKY_STOPS[1:]):
        if t <= y1: return mix(c0, c1, (t - y0) / (y1 - y0))
    return SKY_STOPS[-1][1]
SKY_N = 48
for i in range(SKY_N): col(f'sky{i}', sky_colour(i * HORIZON / (SKY_N - 1)), index=8 + i)
# 56–71: the sun, yellow at its top to magenta at its foot
SUN_N = 16
for i in range(SUN_N):
    t = i / (SUN_N - 1)
    c = mix((255, 236, 110), (255, 130, 60), t / 0.5) if t < 0.5 else mix((255, 130, 60), (255, 40, 150), (t - 0.5) / 0.5)
    col(f'sun{i}', c, index=56 + i)
# 72–95: mountains, the far ground and the stars
col('mback', (74, 18, 104), index=72); col('mbackr', (160, 50, 170), index=73)
col('mfront', (32, 6, 56), index=74); col('ridge', (255, 70, 200), index=75); col('contour', (70, 16, 104), index=76)
col('glow', (255, 96, 180), index=77)
for i in range(8): col(f'far{i}', mix(HAZE, (14, 3, 28), i / 7), index=80 + i)
col('star', (220, 230, 255), index=88); col('star2', (130, 120, 200), index=89)

# 96–: the sprites
col('ol', (12, 4, 22))                                         # outlines
col('trunk', (46, 16, 60)); col('trunk2', (78, 30, 92)); col('frond', (22, 8, 44)); col('frond2', (44, 14, 76))
col('rim', (255, 70, 190)); col('rim2', (255, 160, 225))
col('pole', (70, 66, 100)); col('pole2', (130, 126, 170)); col('lamp', (200, 255, 255))
col('halo', (90, 230, 255), 110); col('halo2', (60, 160, 255), 55)
col('board', (24, 10, 46)); col('neon', (70, 240, 255)); col('neon2', (255, 230, 80)); col('pink', (255, 60, 180))
col('post', (210, 210, 228)); col('post2', (255, 60, 170))
col('pyr', (16, 4, 34), 200); col('pyrl', (0, 220, 255)); col('pyrl2', (0, 120, 200))
col('tyre', (10, 8, 16)); col('glass', (26, 24, 52)); col('glass2', (80, 140, 210)); col('tail', (255, 30, 60))
col('tail2', (255, 150, 120)); col('tailglow', (255, 40, 80), 90); col('plate', (230, 230, 210)); col('bumper', (46, 42, 64))
CAR_COLOURS = {'cyan': [(150, 245, 255), (40, 196, 228), (18, 104, 140)],
               'yellow': [(255, 246, 160), (248, 206, 54), (160, 120, 16)],
               'white': [(255, 255, 255), (214, 214, 230), (124, 124, 150)],
               'green': [(170, 255, 170), (60, 210, 110), (20, 110, 60)],
               'red': [(255, 170, 200), (255, 40, 110), (150, 10, 60)]}
for k, (a, b, c) in CAR_COLOURS.items():
    col(f'{k}0', a); col(f'{k}1', b); col(f'{k}2', c)
col('under', (0, 240, 255), 120)
col('hud', (255, 255, 255)); col('hud2', (60, 10, 80)); col('hudy', (255, 230, 90)); col('hudp', (255, 80, 190))
CHROME = [(210, 250, 255), (150, 220, 255), (100, 180, 250), (250, 250, 255), (255, 150, 220), (255, 80, 170),
          (220, 40, 150), (130, 20, 120)]
for i, c in enumerate(CHROME): col(f'chrome{i}', c)
col('chromeol', (20, 4, 40))
assert _next[0] <= 256, _next[0]


class Pic:
    def __init__(self, w, h): self.w, self.h, self.p = w, h, [[0] * w for _ in range(h)]
    def get(self, x, y): return self.p[y][x] if 0 <= x < self.w and 0 <= y < self.h else 0
    def put(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h: self.p[y][x] = NAME[c] if isinstance(c, str) else c
    def rect(self, x, y, w, h, c):
        for j in range(y, y + h):
            for i in range(x, x + w): self.put(i, j, c)
    def disc(self, cx, cy, r, c):
        for j in range(int(cy - r) - 1, int(cy + r) + 2):
            for i in range(int(cx - r) - 1, int(cx + r) + 2):
                if (i - cx) ** 2 + (j - cy) ** 2 <= r * r: self.put(i, j, c)
    def ellipse(self, cx, cy, rx, ry, c):
        for j in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for i in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((i - cx) / rx) ** 2 + ((j - cy) / ry) ** 2 <= 1: self.put(i, j, c)
    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for k in range(n + 1):
            t = k / n
            self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)
    def poly(self, pts, c):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
                if (y0 <= y + 0.5 < y1) or (y1 <= y + 0.5 < y0):
                    xs.append(x0 + (y + 0.5 - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                for x in range(int(math.ceil(a - 0.5)), int(math.floor(b - 0.5)) + 1): self.put(x, y, c)
    def outline(self, c='ol'):
        out = [row[:] for row in self.p]
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y][x] == 0 and any(self.get(x + dx, y + dy) not in (0, NAME[c])
                                             and PAL[self.get(x + dx, y + dy)][3] == 255
                                             for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out[y][x] = NAME[c]
        self.p = out
        return self
    def flipped(self):
        s = Pic(self.w, self.h)
        s.p = [row[::-1] for row in self.p]
        return s
    def flat(self): return bytes(v for row in self.p for v in row)
    def sub(self, x, y, w, h):
        s = Pic(w, h)
        s.p = [row[x:x + w] for row in self.p[y:y + h]]
        return s

# Bayer 4 × 4, for smooth gradients in few colours
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
def dither(x, y): return (BAYER[y % 4][x % 4] + 0.5) / 16

# ── The sky: 1024 × 180, the same every 512 pixels ───────────────────────────────
SKY_W, SKY_H, PERIOD = 1024, 180, 512
sky = Pic(SKY_W, SKY_H)
for y in range(SKY_H):
    for x in range(SKY_W):
        if y < HORIZON:
            f = y / HORIZON * (SKY_N - 1) + dither(x, y) - 0.5
            sky.p[y][x] = 8 + max(0, min(SKY_N - 1, round(f)))
        else:
            f = min(1, (y - HORIZON) / 60) * 7 + dither(x, y) - 0.5
            sky.p[y][x] = 80 + max(0, min(7, round(f)))
# stars in the upper sky
for _ in range(70):
    x, y = random.randrange(PERIOD), random.randrange(2, 44)
    for k in (0, PERIOD):
        sky.put(x + k, y, 'star' if random.random() < 0.35 else 'star2')
# the sun: bands that open towards its foot
SUN_X, SUN_Y, SUN_R = 300, 60, 34
for y in range(SUN_Y - SUN_R, HORIZON):
    t = (y - (SUN_Y - SUN_R)) / (2 * SUN_R)
    d = y - (SUN_Y - 6)
    if d >= 0:                                  # the gaps: every 7 lines, wider further down
        if (d % 7) < 1 + d // 12: continue
    for x in range(SUN_X - SUN_R, SUN_X + SUN_R + 1):
        if (x - SUN_X) ** 2 + (y - SUN_Y) ** 2 <= SUN_R * SUN_R:
            f = t * (SUN_N - 1) + dither(x, y) - 0.5
            for k in (0, PERIOD):
                if 0 <= x + k < SKY_W: sky.p[y][x + k] = 56 + max(0, min(SUN_N - 1, round(f)))

def ridge(seed, amp, waves):
    """A ridge over one period: its height above the horizon at each x."""
    r = random.Random(seed)
    parts = [(r.randrange(1, waves + 1), r.random() * math.tau, r.random()) for _ in range(6)]
    h = []
    for x in range(PERIOD):
        v = sum(a * math.sin(f * x * math.tau / PERIOD + p) for f, p, a in parts)
        h.append(v)
    lo, hi = min(h), max(h)
    return [round(amp * ((v - lo) / (hi - lo)) ** 1.6) for v in h]

back = ridge(3, 30, 9)
front = ridge(11, 20, 14)
for x in range(SKY_W):
    hb = back[x % PERIOD]
    for y in range(HORIZON - hb, HORIZON):
        sky.p[y][x] = NAME['mback']
    if hb > 1: sky.p[HORIZON - hb][x] = NAME['mbackr']
for x in range(SKY_W):
    hf = front[x % PERIOD]
    for y in range(HORIZON - hf, HORIZON):
        # a wireframe: lines across every 4 pixels down from the top, and a few down the slopes
        sky.p[y][x] = NAME['contour'] if (HORIZON - y) % 5 == 0 and y > HORIZON - hf + 1 else NAME['mfront']
    if hf > 0: sky.p[HORIZON - hf][x] = NAME['ridge']
    if hf > 1 and x % 16 == 0:
        for y in range(HORIZON - hf + 1, HORIZON): sky.p[y][x] = NAME['contour']
for x in range(SKY_W):
    sky.p[HORIZON][x] = NAME['glow']             # the horizon's glowing line

# ── The road's colours in the distance: fog.bin ──────────────────────────────────
FOG_LEVELS = 32
fog = []
for level in range(FOG_LEVELS):
    t = (level / (FOG_LEVELS - 1)) ** 1.3 * 0.92
    for stripe in (0, 1):
        for gridrow in (0, 1):
            road = NEAR['road'][stripe]
            cs = [road, NEAR['rumble'][stripe], NEAR['lane'][stripe] or road,
                  NEAR['grid'][stripe] if gridrow else NEAR['ground'][stripe], NEAR['grid'][stripe]]
            for c in cs:
                r, g, b = mix(c, HAZE, t)
                fog.append(0xFF000000 | r << 16 | g << 8 | b)

# ── Sprites ──────────────────────────────────────────────────────────────────────
sprites = []
def sprite(name, pic): sprites.append((name, pic))

def palm():
    p = Pic(48, 64)
    # the trunk: a gentle curve from the foot to the crown, ringed
    pts = [(22 + 6 * (1 - t) ** 2 * 0 + 5 * t ** 2, 63 - 46 * t) for t in [i / 40 for i in range(41)]]
    for i, (x, y) in enumerate(pts):
        w = 3.2 - 1.4 * i / 40
        for dx in range(-int(w), int(w) + 1):
            p.put(x + dx, y, 'trunk2' if (int(y) // 3) % 2 == 0 and dx < 0 else 'trunk')
        p.put(x - w, y, 'rim')
    cx, cy = pts[-1]
    # the fronds: drooping arcs, dark with a pink rim on their tops
    for k, (ang, length, droop) in enumerate([(-170, 21, 0.9), (-145, 19, 0.7), (-115, 14, 0.5), (-75, 15, 0.5),
                                              (-35, 19, 0.7), (-8, 21, 0.9), (60, 12, 0.6), (120, 12, 0.6)]):
        a = math.radians(ang)
        last = (cx, cy)
        for s in range(1, length + 1):
            t = s / length
            x = cx + math.cos(a) * s
            y = cy + math.sin(a) * s + droop * s * s / length * 1.1
            w = 2.6 * (1 - t) + 0.6
            for dy in range(-int(w), int(w) + 1):
                p.put(x, y + dy, 'frond2' if dy < 0 else 'frond')
            p.put(x, y - w - 0.5, 'rim')
            if s % 3 == 0 and t > 0.2:          # leaflets hanging from it
                p.line(x, y, x - math.sin(a) * 3, y + 3 + 2 * t, 'frond')
            last = (x, y)
    p.disc(cx, cy, 2.5, 'trunk2')
    p.put(cx - 1, cy - 2, 'rim2')
    return p.outline()

def lamp():
    p = Pic(24, 64)
    p.rect(5, 12, 2, 50, 'pole'); p.rect(4, 58, 4, 6, 'pole'); p.rect(5, 12, 1, 50, 'pole2')
    p.line(6, 12, 9, 8, 'pole'); p.line(9, 8, 19, 7, 'pole'); p.line(9, 9, 19, 8, 'pole2')
    p.ellipse(19, 13, 5, 5, 'halo2'); p.ellipse(19, 11, 3.5, 3, 'halo')
    p.rect(16, 8, 6, 2, 'pole2'); p.rect(17, 10, 4, 1, 'lamp')
    return p

def arrow_sign():
    p = Pic(48, 32)
    p.rect(9, 20, 3, 12, 'post'); p.rect(36, 20, 3, 12, 'post')
    p.rect(1, 1, 46, 21, 'board')
    for x in range(1, 47): p.put(x, 1, 'pink'); p.put(x, 21, 'pink')
    for y in range(1, 22): p.put(1, y, 'pink'); p.put(46, y, 'pink')
    for k in range(3):                         # chevrons pointing right
        x0 = 8 + k * 12
        for d in range(7):
            for w in range(3):
                p.put(x0 + d + w, 4 + d, 'neon2'); p.put(x0 + d + w, 18 - d, 'neon2')
    return p.outline()

def billboard():
    p = Pic(64, 44)
    p.rect(12, 34, 3, 10, 'pole'); p.rect(49, 34, 3, 10, 'pole')
    p.rect(1, 1, 62, 34, 'board')
    for x in range(1, 63): p.put(x, 1, 'neon'); p.put(x, 34, 'neon')
    for y in range(1, 35): p.put(1, y, 'neon'); p.put(62, y, 'neon')
    # a little sun over a horizon, and the machine's name
    for y in range(5, 17):
        for x in range(22, 43):
            if (x - 32) ** 2 + (y - 16) ** 2 <= 81 and not (y > 11 and y % 2 == 0):
                p.put(x, y, 'neon2' if y < 11 else 'pink')
    p.rect(6, 17, 52, 1, 'pink')
    text(p, 'NOVA 68', 32, 22, 'neon', centred=True)
    return p.outline()

def pyramid():
    p = Pic(64, 40)
    p.poly([(32, 1), (63, 39), (0, 39)], 'pyr')
    p.line(32, 1, 0, 39, 'pyrl'); p.line(32, 1, 63, 39, 'pyrl'); p.line(0, 39, 63, 39, 'pyrl')
    for k in range(1, 4):                      # the grid on its faces
        y = 1 + k * 38 / 4
        x0, x1 = 32 - (y - 1) * 32 / 38, 32 + (y - 1) * 31 / 38
        p.line(x0, y, x1, y, 'pyrl2')
        p.line(32, 1, 32 + (k - 2) * 12, 39, 'pyrl2')
    return p

def gate_post():
    p = Pic(8, 64)
    for y in range(64):
        c = 'post2' if (y // 6) % 2 else 'post'
        p.rect(2, y, 4, 1, c)
    p.rect(0, 0, 8, 3, 'neon')
    return p.outline()

def banner():
    p = Pic(64, 13)
    p.rect(0, 0, 64, 13, 'board')
    for x in range(64): p.put(x, 0, 'pink'); p.put(x, 12, 'pink')
    text(p, 'CHECKPOINT', 32, 2, 'neon2', centred=True)
    return p

def car(body, w=48, h=30, player=False, lean=0):
    """A car from behind: body = its three colours' names, lean = -1, 0, 1 (turning)."""
    c0, c1, c2 = (f'{body}0', f'{body}1', f'{body}2')
    p = Pic(w, h)
    m = w // 2
    s = lean * (3 if player else 2)
    bw = w - 4                                   # the body's width
    top = h * 0.36                               # where the body starts below the cabin
    # tyres
    p.rect(3, h - 6, 7, 6, 'tyre'); p.rect(w - 10, h - 6, 7, 6, 'tyre')
    # body: a wedge, wider at the bottom
    p.poly([(4, top), (w - 4, top), (w - 1, h - 5), (1, h - 5)], c1)
    p.rect(2, int(top), w - 4, 2, c0)
    p.poly([(1, h - 9), (w - 1, h - 9), (w - 1, h - 5), (1, h - 5)], c2)
    # the cabin, shifted when turning, its window dark with a glint
    cw = bw * (0.62 if player else 0.66)
    x0, x1 = m - cw / 2 + s, m + cw / 2 + s
    p.poly([(x0 + 4, 1), (x1 - 4, 1), (x1, top + 1), (x0, top + 1)], c2)
    p.poly([(x0 + 6, 3), (x1 - 6, 3), (x1 - 2, top), (x0 + 2, top)], 'glass')
    p.line(x0 + 8, 4, x0 + 5, top - 1, 'glass2')
    if lean:                                     # a bit of its side shows
        side = 0 if lean > 0 else w - 3
        p.rect(side, int(top) + 2, 3, int(h - 7 - top), c2)
    # the lights: a bar across for the player's, two lamps for the others
    ly = int(top + (h - top) * 0.32)
    if player:
        p.rect(5, ly, w - 10, 3, 'tail'); p.rect(7, ly + 1, w - 14, 1, 'tail2')
        p.rect(m - 5, ly + 5, 10, 3, 'plate')
        # the spoiler
        p.rect(2, int(top) - 3, w - 4, 2, c2); p.rect(8, int(top) - 1, 2, 2, c2); p.rect(w - 10, int(top) - 1, 2, 2, c2)
        p.rect(3, int(top) - 3, w - 6, 1, c0)
    else:
        p.rect(4, ly, 9, 3, 'tail'); p.rect(w - 13, ly, 9, 3, 'tail')
        p.rect(5, ly + 1, 3, 1, 'tail2'); p.rect(w - 8, ly + 1, 3, 1, 'tail2')
        p.rect(m - 5, ly + 1, 10, 4, 'plate')
    p.rect(3, h - 7, w - 6, 1, 'bumper')
    p.outline()
    if player:                                   # a neon glow under it
        for x in range(4, w - 4): p.put(x, h - 1, 'under') if p.get(x, h - 1) == 0 else None
    return p

# ── The little font, as Greenwood's: 5 × 7 on 7 × 9 with a shadow ─────────────────
GLYPHS = {
    '0': "01110 10001 10011 10101 11001 10001 01110", '1': "00100 01100 00100 00100 00100 00100 01110",
    '2': "01110 10001 00001 00110 01000 10000 11111", '3': "11110 00001 00001 01110 00001 00001 11110",
    '4': "00010 00110 01010 10010 11111 00010 00010", '5': "11111 10000 11110 00001 00001 10001 01110",
    '6': "00110 01000 10000 11110 10001 10001 01110", '7': "11111 00001 00010 00100 01000 01000 01000",
    '8': "01110 10001 10001 01110 10001 10001 01110", '9': "01110 10001 10001 01111 00001 00010 01100",
    'A': "01110 10001 10001 11111 10001 10001 10001", 'B': "11110 10001 10001 11110 10001 10001 11110",
    'C': "01110 10001 10000 10000 10000 10001 01110", 'D': "11100 10010 10001 10001 10001 10010 11100",
    'E': "11111 10000 10000 11110 10000 10000 11111", 'F': "11111 10000 10000 11110 10000 10000 10000",
    'G': "01110 10001 10000 10111 10001 10001 01111", 'H': "10001 10001 10001 11111 10001 10001 10001",
    'I': "01110 00100 00100 00100 00100 00100 01110", 'J': "00111 00010 00010 00010 00010 10010 01100",
    'K': "10001 10010 10100 11000 10100 10010 10001", 'L': "10000 10000 10000 10000 10000 10000 11111",
    'M': "10001 11011 10101 10101 10001 10001 10001", 'N': "10001 10001 11001 10101 10011 10001 10001",
    'O': "01110 10001 10001 10001 10001 10001 01110", 'P': "11110 10001 10001 11110 10000 10000 10000",
    'Q': "01110 10001 10001 10001 10101 10010 01101", 'R': "11110 10001 10001 11110 10100 10010 10001",
    'S': "01111 10000 10000 01110 00001 00001 11110", 'T': "11111 00100 00100 00100 00100 00100 00100",
    'U': "10001 10001 10001 10001 10001 10001 01110", 'V': "10001 10001 10001 10001 10001 01010 00100",
    'W': "10001 10001 10001 10101 10101 10101 01010", 'X': "10001 10001 01010 00100 01010 10001 10001",
    'Y': "10001 10001 01010 00100 00100 00100 00100", 'Z': "11111 00001 00010 00100 01000 10000 11111",
    '!': "00100 00100 00100 00100 00100 00000 00100", '.': "00000 00000 00000 00000 00000 00000 00100",
    '-': "00000 00000 00000 01110 00000 00000 00000", ':': "00000 00100 00000 00000 00000 00100 00000",
    '/': "00001 00010 00010 00100 01000 01000 10000", '+': "00000 00100 00100 11111 00100 00100 00000",
    "'": "00100 00100 01000 00000 00000 00000 00000",
}
FONT_CHARS = ''.join(sorted(GLYPHS))

def text(p, s, x, y, c, centred=False):
    """The little font's letters drawn into a picture (no shadow)."""
    if centred: x -= (len(s) * 6 - 1) // 2
    for ch in s:
        if ch in GLYPHS:
            for j, row in enumerate(GLYPHS[ch].split()):
                for i, b in enumerate(row):
                    if b == '1': p.put(x + i, y + j, c)
        x += 6

def glyph(ch, colour, shadow):
    p = Pic(7, 9)
    rows = GLYPHS[ch].split()
    for y, row in enumerate(rows):
        for x, b in enumerate(row):
            if b == '1': p.put(x + 1, y + 1, shadow)
    for y, row in enumerate(rows):
        for x, b in enumerate(row):
            if b == '1': p.put(x, y, colour)
    return p
font = [glyph(ch, 'hud', 'hud2') for ch in FONT_CHARS]
font_y = [glyph(ch, 'hudy', 'hud2') for ch in FONT_CHARS]     # the same in yellow, for the time

# ── The title: NEON DRIVE in chrome, leaning forward ─────────────────────────────
LOGO = {
    'N': [[(0, 8), (0, 0), (6, 8), (6, 0)]],
    'E': [[(6, 0), (0, 0), (0, 8), (6, 8)], [(0, 4), (4.5, 4)]],
    'O': [[(1, 0), (5, 0), (6, 1), (6, 7), (5, 8), (1, 8), (0, 7), (0, 1), (1, 0)]],
    'D': [[(0, 0), (4, 0), (6, 2), (6, 6), (4, 8), (0, 8), (0, 0)]],
    'R': [[(0, 8), (0, 0), (5, 0), (6, 1), (6, 3), (5, 4), (0, 4)], [(3, 4), (6, 8)]],
    'I': [[(3, 0), (3, 8)], [(1, 0), (5, 0)], [(1, 8), (5, 8)]],
    'V': [[(0, 0), (3, 8), (6, 0)]],
}
def logo_word(word, height=40):
    adv = 31
    w = len(word) * adv + 12
    p = Pic(w, height)
    for i, ch in enumerate(word):
        for stroke in LOGO[ch]:
            pts = [(4 + i * adv + x * 3.6 + (8 - y) * 0.9, 3 + y * 4.1) for x, y in stroke]
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
                for k in range(n + 1):
                    t = k / n
                    p.disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 2.6, 'chrome0')
    # chrome: the colour by the height, a bright line across the middle
    for y in range(height):
        band = min(len(CHROME) - 1, max(0, int((y - 3) / 34 * len(CHROME))))
        for x in range(w):
            if p.p[y][x]: p.p[y][x] = NAME[f'chrome{band}']
    return p.outline('chromeol')

def pieces(p, name):
    """A picture wider than 64 as sprites side by side."""
    out = []
    for k, x in enumerate(range(0, p.w, 64)):
        sprite(f'{name}{k}', p.sub(x, 0, min(64, p.w - x), p.h))
        out.append(min(64, p.w - x))
    return out

sprite('palm', palm())
sprite('lamp', lamp())
sprite('sign', arrow_sign())
sprite('billboard', billboard())
sprite('pyramid', pyramid())
sprite('gatepost', gate_post())
sprite('banner', banner())
for k in ('cyan', 'yellow', 'white', 'green'):
    sprite(f'car_{k}', car(k))
sprite('player', car('red', 64, 36, player=True))
sprite('player_l', car('red', 64, 36, player=True, lean=-1))
sprite('player_r', car('red', 64, 36, player=True, lean=1))
NEON_W = pieces(logo_word('NEON'), 'logo_a')
DRIVE_W = pieces(logo_word('DRIVE'), 'logo_b')

# ── The road ─────────────────────────────────────────────────────────────────────
SEG_LEN = 200
ROAD_W = 1600
curves, heights = [], []
def ease_in(a, b, t): return a + (b - a) * t * t
def ease_out(a, b, t): return a + (b - a) * (1 - (1 - t) * (1 - t))
def ease_in_out(a, b, t): return a + (b - a) * (-math.cos(t * math.pi) / 2 + 0.5)
def road(enter, hold, leave, curve=0.0, rise=0):
    """A stretch of road: it curves in over `enter` segments, holds, curves out; it rises
    `rise` units (falls, if negative) over all of it."""
    y0 = heights[-1] if heights else 0
    total = enter + hold + leave
    for n in range(total):
        if n < enter: c = ease_in(0, curve, n / enter)
        elif n < enter + hold: c = curve
        else: c = ease_out(curve, 0, (n - enter - hold) / leave)
        curves.append(round(c * 16))
        heights.append(round(ease_in_out(y0, y0 + rise, (n + 1) / total)))

SECTIONS = []                                  # (first segment, kind) for the scenery
def section(kind): SECTIONS.append((len(curves), kind))

section('palms');  road(0, 90, 0)                          # the start, straight
road(40, 60, 40, 2.0)                                       # an easy right
section('lamps');  road(30, 60, 30, 0, 1800)                # up a hill
road(50, 50, 50, -3.2, -1800)                               # down, bending left
section('palms');  road(30, 30, 30, 4.0)                    # an S
road(30, 30, 30, -4.0)
section('desert'); road(25, 0, 25, 0, 900); road(25, 0, 25, 0, -900)   # rolling
road(25, 0, 25, 0, 1200); road(25, 0, 25, 0, -1200)
section('palms');  road(60, 110, 60, 3.0, 1500)             # a long sweep right, climbing
section('lamps');  road(40, 40, 40, 0, -1500)               # and down again
road(40, 50, 40, -5.0)                                      # a hard left
section('palms');  road(30, 40, 30, 3.0, 600)
road(30, 30, 30, -2.0, -600)
section('desert'); road(40, 60, 40, 1.5)
section('lamps');  road(40, 80, 40, -3.5, 1000)
road(30, 30, 30, 0, -1000)
section('palms');  road(0, 60, 0)                           # home straight
N = len(curves)
assert abs(heights[-1]) < 2, heights[-1]
heights[-1] = 0
HALF = N // 2

# the scenery along it: kinds of thing, as the assembler's table (neondrive.s) has them
K_PALM, K_LAMP, K_SIGN, K_BILLBOARD, K_PYRAMID, K_GATEPOST, K_BANNER = range(7)
objects = []
def obj(seg, kind, x, flip=0): objects.append((seg % N, kind, int(x), flip))
kind_at = {}
for (start, kind), (end, _) in zip(SECTIONS, SECTIONS[1:] + [(N, None)]):
    for s in range(start, end): kind_at[s] = kind
for s in range(N):
    k = kind_at[s]
    if k == 'palms' and s % 10 == 0:
        for side in (-1, 1): obj(s + random.randrange(2), K_PALM, side * (2300 + random.randrange(500)), side > 0)
    if k == 'lamps' and s % 10 == 0:
        for side in (-1, 1): obj(s, K_LAMP, side * 2000, side > 0)
        if s % 30 == 0:
            for side in (-1, 1): obj(s + 5, K_PALM, side * 3600, side > 0)
    if k == 'desert' and s % 23 == 0:
        side = random.choice((-1, 1))
        obj(s, K_PYRAMID, side * (5000 + random.randrange(4000)), 0)
    if s % 150 == 75:
        side = 1 if (s // 150) % 2 else -1
        obj(s + 3, K_BILLBOARD, side * 2700, 0)
# arrows on the outside of each sharp curve, before and through it
s = 0
while s < N:
    if abs(curves[s]) >= 2.5 * 16:
        d = 1 if curves[s] > 0 else -1
        start = s
        while s < N and curves[s] * d > 0: s += 1
        for k in range(start - 30, min(s, start + 40), 5):
            obj(k, K_SIGN, -d * 2050, d < 0)
    s += 1
# the gates: the start line and halfway
for seg in (0, HALF):
    obj(seg, K_GATEPOST, -(ROAD_W + 260)); obj(seg, K_GATEPOST, ROAD_W + 260)
    obj(seg, K_BANNER, 0)
objects.sort()
segfirst = [0] * (N + 1)
i = 0
for s in range(N + 1):
    while i < len(objects) and objects[i][0] < s: i += 1
    segfirst[s] = i

# ── Writing it out ───────────────────────────────────────────────────────────────
def u32(v): return struct.pack('>I', v & 0xFFFFFFFF)
open('palette.bin', 'wb').write(b''.join(u32(a << 24 | r << 16 | g << 8 | b) for r, g, b, a in PAL))
open('sky.bin', 'wb').write(sky.flat())
open('fog.bin', 'wb').write(b''.join(u32(c) for c in fog))
open('font.bin', 'wb').write(b''.join(p.flat() for p in font + font_y))
open('fontmap.bin', 'wb').write(bytes(FONT_CHARS.index(chr(c)) if chr(c) in FONT_CHARS else
                                      FONT_CHARS.index(chr(c).upper()) if chr(c).upper() in FONT_CHARS else 255
                                      for c in range(32, 128)))
open('track.bin', 'wb').write(b''.join(struct.pack('>hhi', c, 0, y) for c, y in zip(curves, heights)))
open('objects.bin', 'wb').write(b''.join(struct.pack('>HHhH', *o) for o in objects) + struct.pack('>HHhH', 0xFFFF, 0, 0, 0))
open('segfirst.bin', 'wb').write(b''.join(struct.pack('>H', v) for v in segfirst))
blob, offsets = b'', {}
for name, pic in sprites:
    offsets[name] = (len(blob), pic.w, pic.h)
    blob += pic.flat() + bytes(-len(pic.flat()) % 4)
open('sprites.bin', 'wb').write(blob)

with open('assets.i', 'w') as f:
    f.write('; Made by make_assets.py\n\n')
    f.write(f'SEG_LEN         equ     {SEG_LEN}\nROAD_W          equ     {ROAD_W}\n')
    f.write(f'SEGMENTS        equ     {N}\nHALFWAY         equ     {HALF}\nOBJECTS         equ     {len(objects)}\n')
    f.write(f'HORIZON         equ     {HORIZON}\nSKY_W           equ     {SKY_W}\nSKY_PERIOD      equ     {PERIOD}\n')
    f.write(f'FOG_LEVELS      equ     {FOG_LEVELS}\nFONT_CHARS      equ     {len(FONT_CHARS)}\n')
    f.write(f'C_ROAD          equ     {ROAD}\nC_RUMBLE        equ     {RUMBLE}\nC_LANE          equ     {LANE}\n')
    f.write(f'C_GROUND        equ     {GROUND}\nC_GRID          equ     {GRID}\n')
    for name, (off, w, h) in offsets.items():
        u = name.upper()
        f.write(f'S_{u:<14} equ     {off}\nS_{u}_W{" " * max(1, 12 - len(u))} equ     {w}\nS_{u}_H{" " * max(1, 12 - len(u))} equ     {h}\n')
print(f'{N} segments ({N * SEG_LEN} units), {len(objects)} objects, sprites {len(blob)} bytes, colours up to {_next[0] - 1}')

# ── Previews, if asked for ───────────────────────────────────────────────────────
if len(sys.argv) > 1:
    import os
    out = sys.argv[1]
    def png(name, pic, scale=1, back=(40, 40, 40)):
        rows = []
        for y in range(pic.h * scale):
            row = []
            for x in range(pic.w * scale):
                v = pic.p[y // scale][x // scale]
                r, g, b, a = PAL[v]
                row.append(mix(back, (r, g, b), a / 255) if v else back)
            rows.append(row)
        raw = b''.join(b'\0' + bytes(c for px in row for c in px) for row in rows)
        def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
        open(os.path.join(out, name), 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', len(rows[0]), len(rows), 8, 2, 0, 0, 0))
                                                   + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))
    png('sky.png', sky.sub(0, 0, 640, 120), 2)
    sheet = Pic(64 * 8, 64 * 3)
    for i, (name, pic) in enumerate(sprites):
        x0, y0 = (i % 8) * 64, (i // 8) * 64
        for y in range(pic.h):
            for x in range(pic.w):
                if pic.p[y][x]: sheet.p[y0 + y][x0 + x] = pic.p[y][x]
    png('sprites.png', sheet, 3)
