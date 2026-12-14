# Makes Greenwood's graphics, level and tables:  python3 tools/assets/examples/asm/greenwood/make_assets.py
#
#   palette.bin   256 colours, $AARRGGBB
#   far.bin       three strips for the bitmap, 640 wide (a 320-pixel period, drawn twice):
#                 the mountains, the pines and the near forest, back to front
#   tiles0.bin    the playfield's 16 × 16 tiles; map_1.bin … map_3.bin the three levels' maps;
#                 coll.bin what each tile is: 0 air, 1 solid, 2 a platform to jump up through,
#                 3 thorns, 4 a mushroom to bounce on
#   tiles1.bin    the trees behind, cut from one painted picture; map1.bin their map
#   sky_1.bin …   each level's sky: its colour for each line (the line list writes it into colour 0)
#   palette_2.bin, palette_3.bin  the palette at dusk and at night (palette.bin is the day's)
#   sprites.bin   every sprite image; assets.i names where each one is
#   objects_1.bin …  what lives in each level: type.w, x.w, y.w (pixels), ending with type 0
#   preview.png   a look at it all (not used by the game)
#
# Everything is drawn here, with shapes and a little noise; the characters get a dark
# outline added around them so they read against the busy forest.
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'greenwood'))  # writes beside its data, in HD/examples/asm/greenwood
import math, random, struct, zlib

random.seed(68)

# ── The palette ──────────────────────────────────────────────────────────────────
PAL = [(0, 0, 0, 0)] * 256
NAME = {}
def col(name, index, rgb, alpha=255):
    PAL[index] = (*rgb, alpha)
    NAME[name] = index

# 1–11: the bitmap's far layers, tinted towards the sky
col('m0', 1, (168, 202, 190)); col('m1', 2, (146, 184, 172)); col('m2', 3, (126, 166, 156))
col('p0', 4, (104, 150, 128)); col('p1', 5, (84, 130, 110)); col('p2', 6, (68, 112, 94))
col('f0', 7, (96, 152, 88)); col('f1', 8, (72, 128, 72)); col('f2', 9, (56, 108, 60))
col('f3', 10, (42, 88, 50)); col('ft', 11, (64, 70, 50))
# 17–23: the classic font (font.bin uses 16 + its colour): greens, and gold for its red
for i, c in enumerate([(220, 255, 170), (176, 236, 120), (130, 210, 90), (92, 176, 70), (64, 140, 54), (44, 104, 44)]):
    col(f'font{i + 1}', 17 + i, c)
col('font7', 23, (255, 214, 90))
# 24–29: glows, see-through
col('glow0', 24, (240, 255, 170)); col('glow1', 25, (220, 250, 140), 190); col('glow2', 26, (200, 240, 120), 120)
col('glow3', 27, (180, 230, 110), 60); col('ray', 28, (230, 250, 180), 34); col('ray2', 29, (230, 250, 180), 22)
# 32–47: the trees behind (muted, a little dark, so the playfield stands out)
col('t0', 32, (118, 100, 74)); col('t1', 33, (94, 78, 58)); col('t2', 34, (74, 61, 46)); col('t3', 35, (56, 46, 35))
col('tm', 36, (80, 108, 58)); col('l0', 37, (86, 146, 70)); col('l1', 38, (62, 122, 56)); col('l2', 39, (46, 102, 46))
col('l3', 40, (34, 84, 38)); col('l4', 41, (26, 66, 32)); col('fl', 42, (36, 58, 34)); col('fl2', 43, (28, 46, 28))
# 48–95: the playfield
col('g0', 48, (196, 236, 104)); col('g1', 49, (146, 206, 82)); col('g2', 50, (104, 172, 62)); col('g3', 51, (72, 136, 50))
col('g4', 52, (50, 104, 40))
col('d0', 53, (158, 108, 66)); col('d1', 54, (130, 86, 50)); col('d2', 55, (104, 66, 38)); col('d3', 56, (78, 48, 27))
col('d4', 57, (56, 34, 19))
col('s0', 58, (170, 164, 150)); col('s1', 59, (132, 126, 114)); col('s2', 60, (94, 90, 82))
col('w0', 61, (206, 150, 88)); col('w1', 62, (170, 116, 64)); col('w2', 63, (130, 84, 44)); col('w3', 64, (90, 56, 28))
col('b0', 65, (178, 180, 162)); col('b1', 66, (146, 148, 132)); col('b2', 67, (114, 116, 104)); col('b3', 68, (82, 84, 76))
col('mo0', 69, (130, 190, 76)); col('mo1', 70, (96, 154, 60))
col('th0', 71, (124, 90, 100)); col('th1', 72, (82, 54, 66)); col('th2', 73, (200, 190, 170))
col('r0', 74, (236, 86, 66)); col('r1', 75, (180, 50, 40)); col('cream', 76, (246, 236, 212)); col('stem', 77, (226, 210, 178))
col('yel', 78, (252, 218, 84)); col('blu', 79, (118, 176, 244)); col('pnk', 80, (240, 134, 176)); col('wht', 81, (250, 250, 240))
# 96–159: the sprites
col('ol', 96, (26, 22, 18))
col('sk', 97, (248, 202, 156)); col('sk2', 98, (212, 152, 108))
col('hat', 99, (222, 62, 50)); col('hat2', 100, (164, 36, 32)); col('hat3', 101, (252, 118, 96))
col('tu', 102, (74, 124, 224)); col('tu2', 103, (46, 82, 164)); col('tu3', 104, (128, 176, 252))
col('belt', 105, (96, 64, 32)); col('boot', 106, (116, 74, 42)); col('boot2', 107, (78, 48, 28)); col('eye', 108, (22, 22, 30))
col('beard', 109, (240, 240, 236)); col('beard2', 110, (198, 200, 206))
col('be0', 111, (164, 132, 240)); col('be1', 112, (106, 76, 184)); col('be2', 113, (66, 44, 120)); col('be3', 114, (38, 26, 76))
col('by', 115, (252, 212, 64)); col('by2', 116, (212, 160, 30)); col('bk', 117, (40, 32, 24)); col('wing', 118, (226, 244, 255), 150)
col('cap', 119, (124, 84, 44)); col('cap2', 120, (90, 58, 28)); col('nut', 121, (244, 186, 72)); col('nut2', 122, (204, 134, 40))
col('nut3', 123, (255, 234, 160)); col('hrt', 124, (234, 54, 66)); col('hrt2', 125, (156, 24, 44)); col('hrt3', 126, (255, 150, 150))
col('fg0', 127, (14, 36, 18)); col('fg1', 128, (22, 52, 26)); col('fg2', 129, (32, 70, 34))
col('lf0', 130, (226, 160, 52)); col('lf1', 131, (186, 112, 40)); col('lf2', 132, (176, 196, 64)); col('lf3', 133, (130, 150, 40))
col('hud', 134, (252, 252, 240)); col('hud2', 135, (24, 30, 24))
col('lant', 136, (60, 46, 34)); col('lant2', 137, (100, 80, 56)); col('lamp', 138, (255, 230, 120)); col('lampoff', 139, (90, 92, 84))
col('arch0', 140, (150, 150, 136)); col('arch1', 141, (112, 112, 100)); col('arch2', 142, (78, 78, 70))
col('dust', 143, (214, 196, 160), 200); col('dust2', 144, (214, 196, 160), 110)

def rgb(name): return PAL[NAME[name]][:3]

# ── Pictures: 2D arrays of palette indices ───────────────────────────────────────
class Pic:
    def __init__(self, w, h): self.w, self.h, self.p = w, h, [[0] * w for _ in range(h)]
    def get(self, x, y): return self.p[y][x] if 0 <= x < self.w and 0 <= y < self.h else 0
    def put(self, x, y, c, wrap=False):
        x, y = int(round(x)), int(round(y))
        if wrap: x %= self.w
        if 0 <= x < self.w and 0 <= y < self.h: self.p[y][x] = NAME[c] if isinstance(c, str) else c
    def rect(self, x, y, w, h, c, wrap=False):
        for j in range(y, y + h):
            for i in range(x, x + w): self.put(i, j, c, wrap)
    def disc(self, cx, cy, r, c, wrap=False):
        for j in range(int(cy - r) - 1, int(cy + r) + 2):
            for i in range(int(cx - r) - 1, int(cx + r) + 2):
                if (i - cx) ** 2 + (j - cy) ** 2 <= r * r: self.put(i, j, c, wrap)
    def ellipse(self, cx, cy, rx, ry, c, wrap=False):
        for j in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for i in range(int(cx - rx) - 1, int(cx + rx) + 2):
                if ((i - cx) / rx) ** 2 + ((j - cy) / ry) ** 2 <= 1: self.put(i, j, c, wrap)
    def line(self, x0, y0, x1, y1, c, wrap=False):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for k in range(n + 1):
            t = k / n
            self.put(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), c, wrap)
    def poly(self, pts, c, wrap=False):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
                if (y0 <= y + 0.5 < y1) or (y1 <= y + 0.5 < y0):
                    xs.append(x0 + (y + 0.5 - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                for x in range(int(math.ceil(a - 0.5)), int(math.floor(b - 0.5)) + 1): self.put(x, y, c, wrap)
    def outline(self, c='ol'):
        out = [row[:] for row in self.p]
        for y in range(self.h):
            for x in range(self.w):
                if self.p[y][x] == 0 and any(self.get(x + dx, y + dy) not in (0, NAME[c])
                                             for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out[y][x] = NAME[c]
        self.p = out
        return self
    def flat(self): return bytes(v for row in self.p for v in row)
    def sub(self, x, y, w, h):
        s = Pic(w, h)
        s.p = [row[x:x + w] for row in self.p[y:y + h]]
        return s

def noise(seed):
    r = random.Random(seed)
    return lambda: r.random()

# ── The sky ──────────────────────────────────────────────────────────────────────
def mix(a, b, t): return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
SKY_LINES = 256
sky = []
for y in range(SKY_LINES):
    t = y / 160
    if t < 0.55: c = mix((86, 162, 206), (156, 210, 214), t / 0.55)
    elif t < 1: c = mix((156, 210, 214), (222, 238, 190), (t - 0.55) / 0.45)
    else: c = (222, 238, 190)
    sky.append(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2])

# Dusk and night: the same picture in other light. The glows, the font, the HUD, the lamps and the
# hearts keep their colours; the characters change half as much as the forest, so they still read;
# the far layers go towards the sky's new colour.
def sky_of(top, middle, low):
    lines = []
    for y in range(SKY_LINES):
        t = y / 160
        if t < 0.55: c = mix(top, middle, t / 0.55)
        elif t < 1: c = mix(middle, low, (t - 0.55) / 0.45)
        else: c = low
        lines.append(0xFF000000 | c[0] << 16 | c[1] << 8 | c[2])
    return lines

def moody(tint, far_to, far_t):
    keep = set(range(17, 30))
    keep_names = ('hud', 'hud2', 'lamp', 'nut3', 'hrt', 'hrt2', 'hrt3', 'wing', 'glow0')
    pal = []
    for i, (r, g, b, a) in enumerate(PAL):
        if a == 0 or i in keep or i in [NAME[n] for n in keep_names]:
            pal.append((r, g, b, a))
            continue
        k = 0.5 if 96 <= i < 160 else 1.0
        f = [1 - (1 - t) * k for t in tint]
        c = (r * f[0], g * f[1], b * f[2])
        if 1 <= i <= 11: c = mix(c, far_to, far_t)
        pal.append((*[max(0, min(255, round(v))) for v in c], a))
    return pal

MOODS = [
    (PAL, sky),
    (moody((0.95, 0.72, 0.66), (178, 112, 136), 0.45), sky_of((64, 44, 112), (214, 104, 104), (250, 186, 120))),
    (moody((0.40, 0.46, 0.74), (34, 44, 88), 0.6), sky_of((6, 8, 26), (18, 24, 60), (44, 56, 104))),
]

# ── The far layers: three strips, a 320-pixel period ─────────────────────────────
PERIOD = 320
def strip_mountains():
    s = Pic(PERIOD, 150)            # down to the bottom of the screen: it is drawn first, without a mask
    def ridge(x, base, amp, k):
        a = 2 * math.pi * x / PERIOD
        return base - amp * (0.55 * math.sin(a * k + 1.3) + 0.3 * math.sin(a * 3 * k + 0.4) + 0.15 * math.sin(a * 7 * k + 2.0))
    for x in range(PERIOD):
        top_back = int(ridge(x, 40, 26, 1))
        top_front = int(ridge(x + 77, 66, 20, 2))
        for y in range(max(0, top_back), 150): s.put(x, y, 'm0')
        for y in range(max(0, top_front), 150): s.put(x, y, 'm1' if y < top_front + 10 else 'm2')
        # light on the slopes that face the sun
        if ridge(x + 78, 66, 20, 2) > top_front: s.put(x, top_front, 'm0')
    return s

def strip_pines():
    s = Pic(PERIOD, 110)
    rnd = random.Random(7)
    x = 0
    while x < PERIOD:
        h = rnd.randint(38, 70)
        w = rnd.randint(14, 22)
        base = 110
        top = base - h
        for layer in range(5):
            y0 = top + layer * h // 6
            y1 = y0 + h // 3
            half = w * (0.35 + 0.15 * layer) / 2
            s.poly([(x, y0), (x + half, y1), (x - half, y1)], 'p1', wrap=True)
            s.line(x, y0, x - half, y1, 'p0', wrap=True)
        s.rect(x - 1, base - h // 4, 3, h // 4, 'p2', wrap=True)
        x += rnd.randint(9, 17)
    for y in range(96, 110):
        for xx in range(PERIOD): s.put(xx, y, 'p2')
    return s

def strip_forest():
    s = Pic(PERIOD, 120)
    rnd = random.Random(11)
    x = 0
    while x < PERIOD:
        r = rnd.randint(12, 20)
        cy = 120 - rnd.randint(52, 78)
        s.rect(x - 2, cy, 5, 120 - cy, 'ft', wrap=True)
        for k in range(7):
            ox, oy = rnd.randint(-r, r), rnd.randint(-r // 2, r // 2)
            s.disc(x + ox, cy + oy, r * rnd.uniform(0.55, 0.8), 'f2', wrap=True)
        for k in range(6):
            ox, oy = rnd.randint(-r, r // 2), rnd.randint(-r // 2, r // 4)
            s.disc(x + ox - 2, cy + oy - 3, r * rnd.uniform(0.35, 0.55), 'f1', wrap=True)
        for k in range(4):
            s.disc(x + rnd.randint(-r, 0), cy + rnd.randint(-r // 2, 0) - 4, r * 0.25, 'f0', wrap=True)
        x += rnd.randint(16, 30)
    for y in range(100, 120):
        for xx in range(PERIOD):
            s.put(xx, y, 'f3' if y > 104 or (xx * 7 + y * 3) % 5 else 'f2')
    return s

def doubled(s):
    d = Pic(PERIOD * 2, s.h)
    for y in range(s.h):
        d.p[y] = s.p[y] + s.p[y]
    return d

far = [doubled(strip_mountains()), doubled(strip_pines()), doubled(strip_forest())]

# ── The playfield's tiles ────────────────────────────────────────────────────────
T = 16
tiles0, coll = [], []
def tile(pic, kind=0):
    tiles0.append(pic)
    coll.append(kind)
    return len(tiles0) - 1

def dirt(seed, stones=True):
    t = Pic(T, T)
    n = noise(seed)
    for y in range(T):
        for x in range(T):
            v = n()
            t.put(x, y, 'd1' if v < 0.45 else 'd2' if v < 0.8 else 'd3' if v < 0.95 else 'd0')
    if stones:
        r = random.Random(seed)
        for _ in range(r.randint(0, 2)):
            sx, sy = r.randint(2, 12), r.randint(3, 12)
            t.ellipse(sx, sy, r.uniform(1.5, 2.5), r.uniform(1, 1.8), 's1')
            t.put(sx - 1, sy - 1, 's0'); t.put(sx + 1, sy + 1, 's2')
        if r.random() < 0.4:   # a root
            x0 = r.randint(0, 15)
            for y in range(r.randint(4, 10), 16): t.put(x0 + (y // 4) % 2, y, 'd4')
    return t

def grass_top(seed, edge=None):
    t = dirt(seed)
    n = noise(seed + 100)
    for x in range(T):
        depth = 5 + (1 if n() < 0.3 else 0)
        for y in range(depth): t.put(x, y, 'g2' if y > 1 else 'g1')
        t.put(x, depth, 'g3'); t.put(x, depth + 1, 'g4' if n() < 0.6 else 'd3')
        t.put(x, 1, 'g1'); t.put(x, 2, 'g1' if n() < 0.7 else 'g2')
        if n() < 0.35: t.put(x, 0, 'g0')
        else: t.put(x, 0, 0)    # blades: the trees behind show between them
    for x in range(1, T, 3):
        if n() < 0.5: t.put(x, 0, 'g0')
    if edge == 'left':
        for y in range(T):
            for x in range(T):
                if x < [8, 5, 3, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0][y]: t.put(x, y, 0)
        for y in range(2, 9): t.put([8, 5, 3, 2, 1, 1, 0, 0, 0][min(y, 8)], y, 'g1')
    if edge == 'right':
        for y in range(T):
            for x in range(T):
                if 15 - x < [8, 5, 3, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0][y]: t.put(x, y, 0)
        for y in range(2, 9): t.put(15 - [8, 5, 3, 2, 1, 1, 0, 0, 0][min(y, 8)], y, 'g3')
    return t

def dirt_side(seed, side):
    t = dirt(seed)
    for y in range(T):
        x = 0 if side == 'left' else 15
        t.put(x, y, 'd3' if side == 'left' else 'd4')
        if (y * 5 + seed) % 7 < 2: t.put(x + (1 if side == 'left' else -1), y, 'd3')
    return t

def log(part):
    t = Pic(T, T)
    for x in range(T):
        t.put(x, 0, 'w0'); t.put(x, 1, 'w0' if x % 5 else 'w1')
        for y in range(2, 6): t.put(x, y, 'w1' if (x + y * 3) % 7 else 'w2')
        t.put(x, 6, 'w2'); t.put(x, 7, 'w3')
    if part == 'left':
        t.ellipse(2.5, 3.5, 3, 4, 'w0'); t.ellipse(2.5, 3.5, 1.6, 2.4, 'w2'); t.put(2, 3, 'w1')
        for y in range(8): t.put(0, y, 0 if y in (0, 7) else t.get(0, y))
    if part == 'right':
        t.rect(15, 0, 1, 8, 0)
        t.put(14, 0, 0); t.put(14, 7, 0)
    if part == 'mid':
        t.put(7, 4, 'w3'); t.put(8, 4, 'w3'); t.put(8, 5, 'w2')
    if part != 'left':
        for x in (4, 11):
            t.put(x, 8, 'mo1'); t.put(x, 9, 'mo1')   # a little moss hanging under
    return t

def block(seed, moss):
    t = Pic(T, T)
    n = noise(seed)
    for y in range(T):
        for x in range(T):
            t.put(x, y, 'b1' if n() < 0.7 else 'b2')
    for x in range(T): t.put(x, 15, 'b3'); t.put(x, 0, 'b0')
    for y in range(T): t.put(15, y, 'b3'); t.put(0, y, 'b0')
    t.line(3, 6, 7, 9, 'b3'); t.line(10, 4, 12, 7, 'b2')
    if moss:
        for x in range(T):
            d = 2 + int(2 * (math.sin(x * 1.3 + seed) + 1))
            for y in range(d): t.put(x, y, 'mo0' if y < d - 1 else 'mo1')
    return t

def mushroom():
    t = Pic(T, T)
    t.rect(6, 10, 4, 6, 'stem'); t.put(6, 15, 'd2'); t.put(9, 15, 'd2')
    t.ellipse(7.5, 9, 6.5, 4, 'r1'); t.ellipse(7.5, 8, 6, 3.4, 'r0')
    for x, y in ((4, 7), (9, 6), (11, 8), (6, 9)): t.put(x, y, 'cream')
    t.put(10, 7, 'cream')
    t.rect(2, 11, 12, 1, 0); t.rect(6, 11, 4, 1, 'stem')
    return t.outline('d4')

# A big mushroom to bounce on: its cap is a spring
def spring():
    t = Pic(T, T)
    t.rect(5, 9, 6, 7, 'stem'); t.rect(5, 15, 6, 1, 'd2'); t.rect(6, 10, 1, 5, 'cream')
    t.ellipse(7.5, 6, 8, 5.5, 'r1'); t.ellipse(7.5, 5, 7.5, 4.6, 'r0')
    for x, y, w in ((3, 3, 2), (8, 2, 3), (12, 5, 2), (6, 6, 2), (10, 7, 1)): t.rect(x, y, w, 1, 'cream'); t.rect(x, y + 1, w, 1, 'cream')
    t.rect(1, 9, 14, 1, 'r1')
    return t.outline('d4')

def flowers():
    t = Pic(T, T)
    for x, h, c in ((3, 6, 'yel'), (7, 9, 'blu'), (11, 5, 'pnk'), (13, 8, 'yel')):
        t.line(x, 15, x, 15 - h, 'g3')
        t.put(x, 15 - h - 1, c); t.put(x - 1, 15 - h, c); t.put(x + 1, 15 - h, c); t.put(x, 15 - h + 1, c)
        t.put(x, 15 - h, 'wht')
    for x in range(1, 15, 2): t.put(x, 15, 'g2'); t.put(x + 1, 14, 'g1')
    return t

def tuft():
    t = Pic(T, T)
    r = random.Random(5)
    for k in range(9):
        x = 1 + k * 1.6
        h = r.randint(5, 11)
        lean = r.uniform(-2.5, 2.5)
        t.line(x, 15, x + lean, 15 - h, 'g1' if k % 2 else 'g2')
        t.put(round(x + lean), 15 - h, 'g0')
    return t

def thorns():
    t = Pic(T, T)
    for x in range(T):
        h = 6 + int(3 * math.sin(x * 1.7))
        for y in range(16 - h, 16): t.put(x, y, 'th1' if (x + y) % 3 else 'th0')
    for x in range(1, T, 3):
        y = 9 + (x * 7) % 4
        t.put(x, y - 1, 'th2'); t.put(x, y - 2, 'th2'); t.put(x + 1, y, 'th2')
    return t

AIR = tile(Pic(T, T))
GRASS = [tile(grass_top(s), 1) for s in (1, 2, 3)]
GRASS_L = tile(grass_top(4, 'left'), 1)
GRASS_R = tile(grass_top(5, 'right'), 1)
DIRT = [tile(dirt(s), 1) for s in (6, 7, 8, 9)]
DIRT_L = tile(dirt_side(10, 'left'), 1)
DIRT_R = tile(dirt_side(11, 'right'), 1)
LOG_L, LOG_M, LOG_R = tile(log('left'), 2), tile(log('mid'), 2), tile(log('right'), 2)
BLOCK_MOSS = tile(block(12, True), 1)
BLOCK = tile(block(13, False), 1)
MUSHROOM = tile(mushroom())
FLOWERS = tile(flowers())
TUFT = tile(tuft())
THORNS = tile(thorns(), 3)
SPRING = tile(spring(), 4)

# ── The level ────────────────────────────────────────────────────────────────────
# 14 rows, built from parts. Pip jumps about 3½ tiles up and 5 across at a run, so the
# steps are at most 3 tiles and the pits at most 4. In the grid: '#' ground, '=' a log to
# jump up through, 'B' a stone block, '^' thorns, 'm' 'f' 't' a mushroom, flowers, grass;
# and the living: 'P' the start, 'o' an acorn, 'e' a beetle, 'b' a bee, 'L' a lantern
# (where Pip starts again), 'G' the elder's door at the end.
H, W = 14, 216
grid, surface = [], []
def new_level():
    global grid, surface
    grid = [['.'] * W for _ in range(H)]
    surface[:] = [10] * W                # the row of the ground's top, 99 = a pit
surface = [10] * W
def ground(x0, x1, row=10):
    for x in range(x0, x1 + 1): surface[x] = row
def pit(x0, x1):
    for x in range(x0, x1 + 1): surface[x] = 99
def put(x, y, c): grid[y][x] = c
def logs(x, y, n):
    for i in range(n): put(x + i, y, '=')
def blocks(x, y, w, h):
    for j in range(h):
        for i in range(w): put(x + i, y + j, 'B')
def acorns(x, y, n, step=1, rise=0):
    for i in range(n): put(x + i * step, y - (rise if 0 < i < n - 1 else 0), 'o')
def on_ground(x, c): put(x, surface[x] - 1, c)
def thorns_at(x0, x1):
    for x in range(x0, x1 + 1): put(x, surface[x], '^')

# ── Level 1, the morning: the meadow to the first door ──
def level_1():
    # 1 the meadow
    ground(0, 40)
    put(3, 9, 'P'); on_ground(12, 'm'); on_ground(17, 'f'); on_ground(22, 't')
    acorns(8, 8, 3, 2)
    # 2 the first beetle, with acorns over it
    on_ground(32, 'e'); acorns(29, 6, 4, 2, 1)
    # 3 a little pit
    pit(41, 44); acorns(41, 7, 4, 1, 1)
    # 4 a step up, a log above it and a beetle
    ground(45, 46); ground(47, 57, 9); ground(58, 60)
    logs(51, 6, 4); acorns(51, 4, 4); on_ground(54, 'e'); on_ground(48, 'f')
    # 5 thorns, and the first lantern
    ground(61, 71); put(63, 10, '^'); put(64, 10, '^'); put(65, 10, '^'); acorns(63, 7, 3)
    on_ground(68, 'L')
    # 6 logs over a wide pit, a bee above
    pit(72, 86); logs(74, 8, 3); logs(79, 7, 3); logs(84, 8, 3)
    acorns(79, 5, 3); put(81, 3, 'b')
    ground(87, 92); on_ground(89, 't')
    # 7 stone steps up to a ledge with acorns, a bee
    blocks(93, 9, 2, 1); blocks(95, 8, 2, 2); blocks(97, 7, 8, 3)
    acorns(98, 5, 6); put(101, 2, 'b')
    ground(93, 120)
    # 8 two beetles on the flat
    on_ground(108, 'e'); on_ground(116, 'e'); acorns(110, 6, 5, 1, 1); on_ground(113, 'm')
    # 9 a pit, the second lantern
    pit(121, 124); acorns(121, 7, 4, 1, 1)
    ground(125, 150); on_ground(128, 'L'); on_ground(126, 'f')
    # 10 up the logs to acorns high up, down to a beetle and thorns
    logs(132, 8, 4); logs(137, 6, 4); logs(142, 4, 5); acorns(142, 2, 5); acorns(134, 6, 2)
    on_ground(147, 'e'); put(151, 10, '^'); put(152, 10, '^'); put(153, 10, '^')
    ground(151, 156)
    # 11 a high meadow with bees, and a pit after it
    ground(157, 158, 9); ground(159, 170, 8)
    put(162, 4, 'b'); put(168, 3, 'b'); acorns(160, 6, 3, 2); acorns(165, 5, 3, 2); on_ground(166, 'f')
    pit(171, 174); acorns(171, 6, 4, 1, 1)
    # 12 the last lantern, the last run
    ground(175, 215); on_ground(178, 'L'); on_ground(182, 't')
    on_ground(186, 'e'); on_ground(193, 'e'); acorns(185, 6, 3); acorns(191, 6, 3)
    logs(196, 7, 4); put(198, 4, 'b'); acorns(196, 5, 4); on_ground(199, 'm')
    # 13 the elder's door on a little rise, a wall behind it
    ground(203, 210, 9); on_ground(206, 'G'); on_ground(204, 'f'); on_ground(209, 't')
    ground(211, 215, 6)

# ── Level 2, at dusk: the big mushrooms to bounce on ──
# A mushroom 'S' throws Pip about 5 tiles up (7½ with jump held) and 5 or 6 across at a run.
def level_2():
    # 1 the start, a beetle
    ground(0, 30)
    put(3, 9, 'P'); on_ground(9, 't'); acorns(7, 8, 3, 2); on_ground(16, 'm')
    on_ground(22, 'e'); acorns(19, 6, 4, 2, 1)
    # 2 the first mushroom: up to a ledge high above, acorns on the way
    on_ground(33, 'S'); acorns(33, 5, 1); acorns(33, 3, 1)
    ground(31, 44)
    blocks(36, 3, 9, 1); acorns(37, 1, 7)
    on_ground(40, 'e'); on_ground(43, 'f')
    # 3 a pit with logs, a bee
    pit(45, 56); logs(47, 8, 3); logs(52, 7, 3); put(53, 3, 'b'); acorns(52, 5, 3)
    ground(57, 64); on_ground(60, 'L'); on_ground(58, 'f')
    # 4 thorns: bounce over them
    on_ground(64, 'S'); ground(65, 70); thorns_at(65, 70); acorns(65, 4, 6, 1, 1)
    ground(71, 82); on_ground(74, 'e'); on_ground(79, 't')
    # 5 a wall five high, a mushroom at its foot; beetles on top
    ground(83, 84); on_ground(84, 'S')
    ground(85, 100, 5); acorns(86, 3, 5, 1, 1); on_ground(90, 'e'); on_ground(96, 'e'); on_ground(98, 'f')
    # down, and a wide pit with logs and two bees
    ground(101, 104, 8); pit(105, 119); logs(107, 7, 3); logs(112, 6, 3); logs(117, 7, 2)
    put(110, 3, 'b'); put(116, 2, 'b'); acorns(112, 4, 3)
    ground(120, 132); on_ground(123, 'L'); on_ground(127, 'm')
    # 6 mushrooms on logs, up and up to a row of acorns
    on_ground(130, 'e')
    on_ground(133, 'S'); ground(133, 136); logs(137, 7, 2); put(138, 6, 'S'); logs(142, 4, 4); acorns(142, 2, 4)
    ground(137, 150); on_ground(146, 'e'); acorns(145, 7, 4)
    # 7 two pits, a mushroom between them
    pit(151, 154); ground(155, 157); on_ground(156, 'S'); pit(158, 162); acorns(158, 4, 5, 1, 1)
    ground(164, 180); on_ground(166, 'L'); on_ground(172, 'e'); put(175, 4, 'b'); acorns(173, 6, 3)
    # 8 stone steps up, the door on top
    blocks(181, 9, 2, 1); blocks(183, 8, 2, 2); blocks(185, 7, 2, 3)
    ground(181, 215); acorns(187, 5, 4)
    ground(190, 199); on_ground(193, 'e'); put(197, 4, 'b')
    ground(200, 210, 9); on_ground(205, 'G'); on_ground(202, 'f'); on_ground(208, 't')
    ground(211, 215, 6)

# ── Level 3, at night: the fireflies are out, and so are more bees ──
def level_3():
    # 1 the start, by lantern light
    ground(0, 26)
    put(3, 9, 'P'); on_ground(8, 'f'); acorns(7, 8, 3, 2)
    on_ground(15, 'e'); on_ground(21, 'e'); put(18, 4, 'b'); acorns(17, 6, 3)
    # 2 thorns and a pit, a mushroom over both
    ground(27, 30); on_ground(29, 'S'); pit(31, 32); ground(33, 34); thorns_at(33, 34); acorns(31, 3, 4, 1, 1)
    ground(38, 52); on_ground(41, 'L'); on_ground(45, 'e'); put(48, 3, 'b'); acorns(46, 6, 4)
    # 3 a ladder of logs, bees between the rungs
    pit(53, 66); logs(54, 8, 3); logs(58, 6, 3); logs(62, 8, 3); put(57, 3, 'b'); put(63, 4, 'b')
    acorns(58, 4, 3)
    ground(67, 76); on_ground(70, 'm'); on_ground(73, 'e')
    # 4 a high wall: a mushroom on a block to reach it
    blocks(77, 9, 2, 1); put(78, 8, 'S'); ground(77, 78)
    ground(79, 96, 4); acorns(80, 2, 8); on_ground(84, 'e'); on_ground(90, 'e'); on_ground(93, 'f')
    ground(97, 99, 7); ground(100, 104)
    on_ground(102, 'L')
    # 5 thorns in a row, bounce from mushroom to mushroom
    on_ground(104, 'S'); ground(105, 108); thorns_at(105, 108); ground(109, 110); on_ground(110, 'S')
    ground(111, 114); thorns_at(111, 114); acorns(105, 4, 4); acorns(111, 4, 4)
    ground(119, 132); on_ground(122, 'e'); on_ground(128, 'e'); put(125, 3, 'b'); acorns(124, 6, 4)
    # 6 the widest pit: logs and a mushroom on a log
    pit(133, 150); logs(135, 8, 3); put(136, 7, 'S'); logs(140, 4, 4); acorns(140, 2, 4); logs(146, 7, 3)
    put(143, 7, 'b')
    ground(151, 162); on_ground(153, 'L'); on_ground(157, 't')
    # 7 the last climb: stone steps and bees
    blocks(163, 9, 2, 1); blocks(165, 8, 2, 2); blocks(167, 7, 2, 3); blocks(169, 6, 6, 4)
    ground(163, 180); acorns(169, 4, 6); put(172, 1, 'b')
    ground(175, 186, 8); on_ground(179, 'e'); on_ground(184, 'e'); put(182, 3, 'b')
    ground(187, 199); acorns(190, 7, 5, 1, 1); on_ground(196, 'm')
    # 8 the elder's door at last
    ground(200, 210, 9); on_ground(205, 'G'); on_ground(202, 'f'); on_ground(208, 'f')
    ground(211, 215, 6)

def build(layout, seed):
    '''A level: its map (tile numbers), the things in it, where Pip starts and where the door is.'''
    new_level()
    layout()
    for x in range(W):
        for y in range(min(surface[x], H), H):
            if grid[y][x] == '.': grid[y][x] = '#'
    rows = [''.join(row) for row in grid]
    assert H == 14 and W <= 256, (H, W)

    def solid(x, y):
        if x < 0 or x >= W: return True
        if y < 0 or y >= H: return False
        return rows[y][x] == '#'

    rnd = random.Random(seed)
    tiles, things = [], []
    start = goal = None
    for y in range(H):
        for x in range(W):
            c = rows[y][x]
            t = AIR
            if c == '#':
                l, r = solid(x - 1, y), solid(x + 1, y)
                if not solid(x, y - 1):
                    t = GRASS_L if not l else GRASS_R if not r else rnd.choice(GRASS)
                else:
                    t = DIRT_L if not l else DIRT_R if not r else rnd.choice(DIRT)
            elif c == '=':
                t = LOG_L if rows[y][x - 1] != '=' else LOG_R if x + 1 >= W or rows[y][x + 1] != '=' else LOG_M
            elif c == 'B': t = BLOCK_MOSS if y == 0 or rows[y - 1][x] != 'B' else BLOCK
            elif c == '^': t = THORNS
            elif c == 'S': t = SPRING
            elif c == 'm': t = MUSHROOM
            elif c == 'f': t = FLOWERS
            elif c == 't': t = TUFT
            elif c == 'P': start = (x * 16 + 8, y * 16 + 16)
            elif c == 'o': things.append((1, x * 16 + 8, y * 16 + 12))
            elif c == 'e': things.append((2, x * 16 + 8, y * 16 + 16))
            elif c == 'b': things.append((3, x * 16 + 8, y * 16 + 8))
            elif c == 'L': things.append((4, x * 16 + 8, y * 16 + 16))
            elif c == 'G': goal = (x * 16 + 8, y * 16 + 16); things.append((5, x * 16 + 8, y * 16 + 16))
            tiles.append(t)
    assert start and goal, layout.__name__
    return tiles, things, start, goal

LEVELS = [build(level_1, 3), build(level_2, 4), build(level_3, 5)]
map0, objects, start, goal = LEVELS[0]

# ── The trees behind: one picture, cut into tiles ────────────────────────────────
BW, BH = 1024, 256
bg = Pic(BW, BH)
GROUND1 = 150                    # the trees' ground in the picture
r = random.Random(21)
# light from the canopy, slanting down to the right
for k in range(9):
    x0 = r.randint(0, BW)
    w = r.randint(14, 30)
    bg.poly([(x0, 0), (x0 + w, 0), (x0 + w + 90, GROUND1), (x0 + 90, GROUND1)], 'ray2' if k % 2 else 'ray', wrap=True)
trees = []
x = 40
while x < BW:
    trees.append((x, r.randint(22, 40)))
    x += r.randint(130, 190)
for tx, tw in trees:
    # the trunk, with its roots
    for y in range(0, GROUND1 + 4):
        flare = max(0, (y - (GROUND1 - 22))) * 0.9
        x0, x1 = tx - tw / 2 - flare, tx + tw / 2 + flare
        for xx in range(int(x0), int(x1) + 1):
            f = (xx - x0) / max(1, x1 - x0)
            c = 't0' if f < 0.18 else 't1' if f < 0.55 else 't2' if f < 0.85 else 't3'
            if (xx * 3 + y // 5) % 11 == 0: c = 't3'
            bg.put(xx, y, c, wrap=True)
    for k in range(5):  # moss
        my = r.randint(50, GROUND1 - 16)
        bg.ellipse(tx - tw / 2 + 3, my, 3, 7, 'tm', wrap=True)
    for side in (-1, 1):   # branches
        by = r.randint(34, 56)
        bg.line(tx, by + 10, tx + side * (tw + 26), by - 6, 't2', wrap=True)
        bg.line(tx, by + 11, tx + side * (tw + 26), by - 5, 't3', wrap=True)
# the canopy over everything
for k in range(70):
    cx, cy = r.randint(0, BW), r.randint(-6, 40)
    rr = r.randint(14, 30)
    bg.disc(cx, cy, rr, 'l3', wrap=True)
for k in range(90):
    cx, cy = r.randint(0, BW), r.randint(-10, 40)
    bg.disc(cx, cy, r.randint(8, 18), 'l2', wrap=True)
for k in range(70):
    cx, cy = r.randint(0, BW), r.randint(-6, 34)
    bg.disc(cx - 2, cy - 2, r.randint(4, 10), 'l1', wrap=True)
for k in range(60):
    cx, cy = r.randint(0, BW), r.randint(-4, 30)
    bg.disc(cx - 3, cy - 3, r.randint(2, 5), 'l0', wrap=True)
# hanging leaves under the canopy
for k in range(140):
    cx = r.randint(0, BW)
    y0 = r.randint(30, 56)
    if bg.get(cx % BW, y0 - 6) in (NAME['l2'], NAME['l3'], NAME['l1']):
        bg.line(cx, y0 - 6, cx + r.randint(-2, 2), y0 + r.randint(2, 12), 'l2', wrap=True)
# bushes and ferns along the ground
for k in range(46):
    cx = r.randint(0, BW)
    rr = r.randint(8, 18)
    bg.disc(cx, GROUND1 - rr // 2, rr, 'l3', wrap=True)
    bg.disc(cx - 3, GROUND1 - rr // 2 - 3, rr * 0.6, 'l2', wrap=True)
    bg.disc(cx - 5, GROUND1 - rr // 2 - 6, rr * 0.3, 'l1', wrap=True)
for y in range(GROUND1, BH):
    for xx in range(BW): bg.put(xx, y, 'fl' if y < GROUND1 + 6 else 'fl2')

tiles1, map1, seen = [Pic(T, T)], [], {bytes(T * T): 0}
for ty in range(BH // T):
    for tx in range(BW // T):
        t = bg.sub(tx * T, ty * T, T, T)
        key = t.flat()
        if key not in seen:
            seen[key] = len(tiles1)
            tiles1.append(t)
        map1.append(seen[key])
assert len(tiles1) < 4096

# ── Sprites ──────────────────────────────────────────────────────────────────────
sprites = []      # (name, pic)
def sprite(name, pic): sprites.append((name, pic))

def gnome(frame):
    """Pip, facing right, 18 × 26 with the outline. frame: idle0/1, run0–5, jump, fall, hurt."""
    p = Pic(18, 26)
    bob = 0
    legs = (0, 0, 0, 0)       # back foot dx, dy, front foot dx, dy
    arms = (0, 0)             # back hand dy, front hand dy
    if frame.startswith('run'):
        k = int(frame[3:])
        a = k / 6 * 2 * math.pi
        legs = (round(-3 * math.cos(a)), -round(max(0, 2 * math.sin(a))), round(3 * math.cos(a)), -round(max(0, -2 * math.sin(a))))
        arms = (round(2 * math.cos(a)), round(-2 * math.cos(a)))
        bob = 1 if k in (1, 4) else 0
    elif frame == 'jump': legs, arms = (-1, -3, 3, -2), (-4, -4)
    elif frame == 'fall': legs, arms = (-3, 0, 3, -1), (-5, -3)
    elif frame == 'idle1': bob = 1
    elif frame == 'hurt': legs, arms = (-2, -1, 2, -1), (-5, -5)
    y = 1 + bob
    # legs and boots
    for (dx, dy), back in (((legs[0], legs[1]), True), ((legs[2], legs[3]), False)):
        bx = (6 if back else 10) + dx
        p.rect(bx, y + 18 + dy, 2, 3, 'tu2' if back else 'tu')
        p.rect(bx - 1, y + 21 + dy, 4, 2, 'boot2' if back else 'boot')
    # body
    p.ellipse(8.5, y + 16, 4.6, 4.2, 'tu')
    p.rect(5, y + 16, 8, 1, 'belt'); p.put(9, y + 16, 'yel')
    p.put(6, y + 13, 'tu3'); p.put(6, y + 14, 'tu3')
    p.rect(11, y + 17, 2, 3, 'tu2')
    # hands
    p.rect(3, y + 15 + arms[0], 2, 2, 'sk2')
    p.rect(13, y + 15 + arms[1], 2, 2, 'sk')
    # head and beard
    p.ellipse(9, y + 9, 4.2, 3.6, 'sk')
    p.put(13, y + 9, 'sk'); p.put(13, y + 10, 'sk2')                  # nose
    p.put(11, y + 8, 'eye') if frame != 'hurt' else p.line(10, y + 8, 12, y + 8, 'eye')
    p.ellipse(9, y + 12, 4, 2.2, 'beard'); p.put(6, y + 12, 'beard2'); p.put(7, y + 13, 'beard2')
    # the hat, its tip bending back
    p.poly([(4, y + 7), (14, y + 7), (11, y + 3), (6, y - 1), (3, y + 1), (6, y + 3)], 'hat')
    p.line(5, y + 6, 9, y + 2, 'hat2'); p.line(4, y + 7, 13, y + 7, 'hat2')
    p.line(9, y + 5, 11, y + 4, 'hat3')
    p.put(3, y + 1, 'hat2')
    return p.outline()

for f in ['idle0', 'idle1', 'run0', 'run1', 'run2', 'run3', 'run4', 'run5', 'jump', 'fall', 'hurt']:
    sprite('pip_' + f, gnome(f))

def beetle(frame):
    p = Pic(18, 14)
    if frame == 'flat':
        p.ellipse(9, 11, 7.5, 2.4, 'be1'); p.line(4, 10, 12, 10, 'be0')
        return p.outline()
    k = int(frame)
    for i, lx in enumerate((5, 9, 13)):
        dx = (1 if (i + k) % 2 else -1)
        p.line(lx, 10, lx + dx, 12, 'bk')
    p.ellipse(8, 7.5, 7, 5, 'be2')
    p.ellipse(7.5, 6.5, 6, 4, 'be1')
    p.line(3, 5, 7, 3, 'be0'); p.put(8, 3, 'be0')
    p.line(8, 3, 8, 11, 'be3')
    p.ellipse(15, 8.5, 2.2, 2, 'bk'); p.put(16, 8, 'wht')
    p.line(16, 6, 17, 3 + k, 'bk')
    return p.outline()

for f in ['0', '1', 'flat']:
    sprite('beetle_' + f, beetle(f))

def bee(frame):
    p = Pic(18, 16)
    up = frame == '0'
    p.ellipse(7, 4 if up else 6, 4, 2.6 if up else 2, 'wing'); p.ellipse(11, 4 if up else 6, 3.4, 2.2 if up else 1.8, 'wing')
    p.ellipse(9, 10, 6, 4.2, 'by')
    p.rect(7, 6, 2, 8, 'bk'); p.rect(11, 6, 2, 8, 'bk')
    p.ellipse(9, 11, 5, 2, 'by2')
    p.ellipse(15, 9, 2.4, 2.4, 'bk'); p.put(16, 8, 'wht')
    p.line(3, 10, 1, 11, 'bk')
    return p.outline()

for f in ['0', '1']:
    sprite('bee_' + f, bee(f))

def acorn(frame):
    p = Pic(12, 14)
    p.ellipse(5.5, 8.5, 4, 4.5, 'nut2'); p.ellipse(5, 8, 3.2, 3.8, 'nut')
    p.put(3, 7, 'nut3'); p.put(3, 8, 'nut3'); p.put(4, 6, 'nut3')
    p.ellipse(5.5, 4.5, 5, 2.4, 'cap'); p.line(1, 5, 10, 5, 'cap2')
    for x in range(2, 10, 2): p.put(x, 4, 'cap2')
    p.rect(5, 1, 1, 2, 'cap2')
    if frame == '1': p.put(7, 9, 'nut3'); p.put(8, 8, 'wht')
    return p.outline()

for f in ['0', '1']:
    sprite('acorn_' + f, acorn(f))

def sparkle(size):
    p = Pic(9, 9)
    p.line(4, 4 - size, 4, 4 + size, 'glow0'); p.line(4 - size, 4, 4 + size, 4, 'glow0')
    if size > 1: p.put(3, 3, 'glow1'); p.put(5, 5, 'glow1'); p.put(3, 5, 'glow1'); p.put(5, 3, 'glow1')
    p.put(4, 4, 'wht')
    return p

for s in (4, 3, 2, 1):
    sprite(f'sparkle_{4 - s}', sparkle(s))

def heart():
    p = Pic(11, 10)
    p.disc(3, 3, 2.6, 'hrt'); p.disc(7, 3, 2.6, 'hrt')
    p.poly([(0.5, 4), (9.5, 4), (5, 9)], 'hrt')
    p.put(2, 2, 'hrt3'); p.put(3, 2, 'hrt3'); p.line(6, 7, 8, 5, 'hrt2')
    return p.outline()
sprite('heart', heart())

def lantern(lit):
    p = Pic(14, 30)
    p.rect(6, 6, 2, 24, 'lant'); p.rect(6, 6, 1, 24, 'lant2')
    p.rect(3, 4, 8, 2, 'lant')
    p.rect(4, 7, 6, 7, 'lamp' if lit else 'lampoff'); p.rect(4, 7, 6, 1, 'lant'); p.rect(4, 13, 6, 1, 'lant')
    p.rect(6, 7, 2, 7, 'lant')
    if lit: p.put(5, 9, 'wht'); p.put(8, 10, 'wht')
    p.rect(3, 28, 8, 2, 'lant')
    return p.outline()
sprite('lantern_off', lantern(False))
sprite('lantern_on', lantern(True))

def glow(size):
    p = Pic(size, size)
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / (size / 2)
            if d < 0.35: p.put(x, y, 'glow0')
            elif d < 0.6: p.put(x, y, 'glow1')
            elif d < 0.8: p.put(x, y, 'glow2')
            elif d < 1: p.put(x, y, 'glow3')
    return p
sprite('mote', glow(7))
sprite('halo', glow(24))

def door():
    p = Pic(40, 56)
    p.ellipse(20, 22, 18, 20, 'arch1'); p.rect(2, 22, 36, 34, 'arch1')
    p.ellipse(20, 23, 12, 14, 'glow1'); p.rect(8, 23, 24, 33, 'glow1')
    p.ellipse(20, 26, 8, 10, 'glow0'); p.rect(12, 26, 16, 30, 'glow0')
    for k in range(7):
        a = math.pi * (k + 0.5) / 7
        x0, y0 = 20 - 15 * math.cos(a), 22 - 17 * math.sin(a)
        p.line(x0, y0, 20 - 19 * math.cos(a), 22 - 21 * math.sin(a), 'arch2')
    for y in (30, 40, 50): p.rect(2, y, 5, 1, 'arch2'); p.rect(33, y, 5, 1, 'arch2')
    p.rect(2, 22, 1, 34, 'arch0'); p.line(6, 10, 14, 4, 'arch0')
    for x in range(4, 38, 5): p.put(x, 55, 'mo0'); p.put(x + 1, 54, 'mo1')
    p.ellipse(9, 8, 5, 3, 'mo1'); p.ellipse(30, 6, 6, 3, 'mo0')
    return p.outline()
sprite('door', door())

def fern(seed):
    p = Pic(64, 44)
    r = random.Random(seed)
    for k in range(5):
        x0 = 8 + k * 11 + r.randint(-3, 3)
        lean = r.uniform(-1, 1) * 18
        h = r.randint(26, 42)
        prev = None
        for i in range(h):
            t = i / h
            x = x0 + lean * t * t
            y = 43 - i
            p.put(x, y, 'fg1')
            if i % 3 == 0 and i > 4:
                span = (1 - t) * 9 + 2
                p.line(x, y, x - span, y + span * 0.35 - 2, 'fg0')
                p.line(x, y, x + span, y + span * 0.35 - 2, 'fg2' if k % 2 else 'fg1')
    p.rect(0, 40, 64, 4, 'fg0')
    return p
sprite('fern_0', fern(1))
sprite('fern_1', fern(2))

def leaf(frame, c0, c1):
    p = Pic(7, 6)
    if frame == 0:
        p.ellipse(3, 3, 3, 1.6, c0); p.line(1, 3, 5, 3, c1)
    else:
        p.ellipse(3, 3, 1.4, 2.6, c0); p.line(3, 1, 3, 5, c1)
    return p
for i, (a, b) in enumerate((('lf0', 'lf1'), ('lf2', 'lf3'))):
    sprite(f'leaf{i}_0', leaf(0, a, b)); sprite(f'leaf{i}_1', leaf(1, a, b))

def puff(k):
    p = Pic(12, 8)
    rr = 1.5 + k
    p.disc(3, 5, rr * 0.7, 'dust2' if k > 1 else 'dust'); p.disc(8, 5, rr * 0.7, 'dust2' if k > 1 else 'dust')
    p.disc(5.5, 4, rr * 0.6, 'dust2' if k > 1 else 'dust')
    return p
for k in range(3): sprite(f'puff_{k}', puff(k))

# the little font: digits, a times sign and the letters, 5 × 7 drawn on 7 × 9 with a shadow
GLYPHS = {
    '0': "01110 10001 10011 10101 11001 10001 01110", '1': "00100 01100 00100 00100 00100 00100 01110",
    '2': "01110 10001 00001 00110 01000 10000 11111", '3': "11110 00001 00001 01110 00001 00001 11110",
    '4': "00010 00110 01010 10010 11111 00010 00010", '5': "11111 10000 11110 00001 00001 10001 01110",
    '6': "00110 01000 10000 11110 10001 10001 01110", '7': "11111 00001 00010 00100 01000 01000 01000",
    '8': "01110 10001 10001 01110 10001 10001 01110", '9': "01110 10001 10001 01111 00001 00010 01100",
    'x': "00000 00000 10001 01010 00100 01010 10001",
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
}
FONT_CHARS = ''.join(sorted(GLYPHS))      # the times sign is 'x': the letters are upper case
font = []
for ch in FONT_CHARS:
    p = Pic(7, 9)
    rows = GLYPHS[ch].split()
    for y, row in enumerate(rows):
        for x, b in enumerate(row):
            if b == '1':
                p.put(x + 1, y + 1, 'hud2'); p.put(x, y, 'hud')
    for y, row in enumerate(rows):          # the letter over its own shadow
        for x, b in enumerate(row):
            if b == '1': p.put(x, y, 'hud')
    font.append(p)

# ── Writing it out ───────────────────────────────────────────────────────────────
def u32(v): return struct.pack('>I', v)
open('palette.bin', 'wb').write(b''.join(u32(a << 24 | r << 16 | g << 8 | b) for r, g, b, a in PAL))
open('far.bin', 'wb').write(b''.join(s.flat() for s in far))
open('tiles0.bin', 'wb').write(b''.join(t.flat() for t in tiles0))
open('coll.bin', 'wb').write(bytes(coll) + bytes(-len(coll) % 4))
for n, (tiles, things, _, _) in enumerate(LEVELS, 1):
    open(f'map_{n}.bin', 'wb').write(b''.join(struct.pack('>H', t) for t in tiles))
    open(f'objects_{n}.bin', 'wb').write(b''.join(struct.pack('>HHH', *o) for o in things) + struct.pack('>HHH', 0, 0, 0))
open('tiles1.bin', 'wb').write(b''.join(t.flat() for t in tiles1))
open('map1.bin', 'wb').write(b''.join(struct.pack('>H', t) for t in map1))
for n, (pal, lines) in enumerate(MOODS, 1):
    open(f'sky_{n}.bin', 'wb').write(b''.join(u32(c) for c in lines))
    if n > 1: open(f'palette_{n}.bin', 'wb').write(b''.join(u32(a << 24 | r << 16 | g << 8 | b) for r, g, b, a in pal))
open('font.bin', 'wb').write(b''.join(p.flat() for p in font))
# ASCII 32–127 → the little font's character, 255 = none (a space)
open('fontmap.bin', 'wb').write(bytes(FONT_CHARS.index(chr(c)) if chr(c) in FONT_CHARS else
                                      FONT_CHARS.index(chr(c).upper()) if chr(c).upper() in FONT_CHARS else 255 for c in range(32, 128)))
# sin(i · 2π / 256) · 256, words
open('sine.bin', 'wb').write(b''.join(struct.pack('>h', round(math.sin(i * math.pi / 128) * 256)) for i in range(256)))

blob, offsets = b'', {}
for name, pic in sprites:
    offsets[name] = (len(blob), pic.w, pic.h)
    blob += pic.flat()
    blob += bytes(-len(blob) % 4)
open('sprites.bin', 'wb').write(blob)

with open('assets.i', 'w') as f:
    f.write('; Made by make_assets.py\n\n')
    f.write(f'LEVEL_W         equ     {W}\nLEVEL_H         equ     {H}\n')
    f.write(f'LEVELS          equ     {len(LEVELS)}\n')
    for n, (_, _, (sx, sy), (gx, _)) in enumerate(LEVELS, 1):
        f.write(f'START{n}_X        equ     {sx}\nSTART{n}_Y        equ     {sy}\nGOAL{n}_X         equ     {gx}\n')
    f.write(f'BG_W            equ     {BW // T}\nBG_H            equ     {BH // T}\nBG_GROUND       equ     {GROUND1}\n')
    f.write(f'FAR_W           equ     {PERIOD * 2}\n')
    for i, s in enumerate(far): f.write(f'FAR{i}_H          equ     {s.h}\n')
    f.write(f'SKY_LINES       equ     {SKY_LINES}\nTILES1          equ     {len(tiles1)}\n')
    f.write(f"FONT_CHARS      equ     {len(FONT_CHARS)}\n; the little font's characters, in order: {FONT_CHARS}\n")
    for ch in FONT_CHARS:
        label = {'!': 'BANG', '.': 'DOT', '-': 'DASH', ':': 'COLON'}.get(ch, ch.upper() if ch != 'x' else 'TIMES')
        f.write(f'CH_{label:<12} equ     {FONT_CHARS.index(ch)}\n')
    for name, (off, w, h) in offsets.items():
        u = name.upper()
        f.write(f'S_{u:<14}equ     {off}\nS_{u}_W{"":<{max(0, 12 - len(u))}}equ     {w}\nS_{u}_H{"":<{max(0, 12 - len(u))}}equ     {h}\n')

# ── A preview: the parts, and the start of the level as the game might show it ──
def png(name, rows):
    h, w = len(rows), len(rows[0])
    raw = b''.join(b'\0' + bytes(v for px in row for v in px) for row in rows)
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(name, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

def over(dst, c):
    r, g, b, a = PAL[c]
    return tuple(round(dst[i] + ([r, g, b][i] - dst[i]) * a / 255) for i in range(3))

VW, VH = 320, 180
def scene(camx, camy):
    img = [[tuple((sky[min(SKY_LINES - 1, y + camy // 4)] >> s) & 255 for s in (16, 8, 0)) for x in range(VW)] for y in range(VH)]
    for s, div, top in ((far[0], 16, 34), (far[1], 8, 58), (far[2], 4, 78)):
        ox = (camx // div) % PERIOD
        ty = top - camy // (div // 2)
        for y in range(s.h):
            if 0 <= ty + y < VH:
                for x in range(VW):
                    c = s.p[y][ox + x]
                    if c: img[ty + y][x] = PAL[c][:3]
    # tile layer 1
    sx, sy = camx // 2, GROUND1 - 150 + camy // 2   # as the game does
    for y in range(VH):
        for x in range(VW):
            c = bg.p[(y + sy) % BH][(x + sx) % BW]
            if c: img[y][x] = over(img[y][x], c)
    for y in range(VH):
        for x in range(VW):
            wx, wy = x + camx, y + camy
            if 0 <= wy < H * 16 and 0 <= wx < W * 16:
                t = tiles0[map0[(wy // 16) * W + wx // 16]]
                c = t.p[wy % 16][wx % 16]
                if c: img[y][x] = over(img[y][x], c)
    def blit(pic, px, py):
        for y in range(pic.h):
            for x in range(pic.w):
                c = pic.p[y][x]
                if c and 0 <= py + y < VH and 0 <= px + x < VW: img[py + y][px + x] = over(img[py + y][px + x], c)
    spr = dict(sprites)
    blit(spr['pip_run2'], start[0] - camx - 9, start[1] - camy - 26)
    for t, ox, oy in objects:
        name = {1: 'acorn_0', 2: 'beetle_0', 3: 'bee_0', 4: 'lantern_off', 5: 'door'}[t]
        p = spr[name]
        blit(p, ox - camx - p.w // 2, oy - camy - (p.h if t in (2, 4, 5) else p.h // 2))
    blit(spr['fern_0'], 20, VH - 40); blit(spr['fern_1'], 230, VH - 36)
    for k, (x, y) in enumerate(((60, 40), (140, 70), (250, 30))):
        blit(spr['mote'], x, y)
    return img

shots = [scene(0, 20), scene(560, 10)]
sheet = [[(40, 44, 40)] * 640 for _ in range(176)]
x = 4
for name, pic in sprites:
    if x + pic.w * 2 > 640: break
    for y in range(pic.h):
        for xx in range(pic.w):
            c = pic.p[y][xx]
            if c:
                for dy in range(2):
                    for dx in range(2): sheet[4 + y * 2 + dy][x + xx * 2 + dx] = over((40, 44, 40), c)
    x += pic.w * 2 + 4
for i, t in enumerate(tiles0):
    for y in range(16):
        for xx in range(16):
            c = t.p[y][xx]
            if c:
                for dy in range(2):
                    for dx in range(2): sheet[100 + (i // 18) * 36 + y * 2 + dy][4 + (i % 18) * 34 + xx * 2 + dx] = PAL[c][:3]
png('preview.png', [a + b for a, b in zip(shots[0], shots[1])] + [row for row in sheet])
print(f'level {W} × {H}, {len(tiles0)} playfield tiles, {len(tiles1)} tiles behind, {len(sprites)} sprites, '
      f'{len(objects)} things, {len(blob)} bytes of sprites')
