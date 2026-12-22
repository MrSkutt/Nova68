# Makes Echo Valley's landscape, colours and tables:  python3 tools/assets/examples/asm/echovalley/make_assets.py
# (half a minute; the same each time)
#
#   heights.bin    the landscape, 256 across (it goes round) × 1024 along the valley (it goes round too): a byte each, 0–127
#   colours.bin    what is there, a byte each: 0–21 the ground from shadow to light, 22–25 water, 26–29 a village's light
#   palettes.bin   for each mood (dusk, night, the cave, its end, the city, its dawn, the sea at sunset, at night): 240 colours, the 30 above in 8 steps of haze, then 8 of a light that is lit
#   sky.bin        for each mood but the cave's: 124 lines × 3 colours: the sky, the sun (or the moon), a star
#   skypic.bin     640 × 124: the sky (0), the sun's disc and the stars
#   path.bin       where the valley's middle is, 1024 words 8.8, and the first few once more
#   slices.bin     the distances the ground is drawn at, from the nearest: distance 8.8.l, 88 / distance 16.16.l, haze.w, whole distance.w
#   rock.bin       the cave's wall, 160 round (and the same once more beside it) × 256 along, which goes round: how far in it
#                  reaches, 0–56
#   rockcol.bin    … and its colours, 160 × 256: 0–21
#   ringhaze.bin   the cave's haze (30 · 0–7, twice in a word) for each 8 points of distance
#   bends.bin      96 × 320 words: a cosine once round (twice over), 0–95 high: a ring moved to one side
#   citysky.bin    as skypic.bin, for the city: a smaller moon, higher up
#   city.bin       32 × 32 blocks, a byte each: 0 street, otherwise a house: its height in eighths of a block (bits 0–4) and which
#                  two of the facades it has (bits 6–7)
#   facades.bin    8 facades, each 64 across × 256 up from the street, column by column, then half, a quarter and an eighth as
#                  big, for those far off. Colours: 1 + 0–13 (WALL …), 1 + 14–29 a window, one of 16 groups
#   citylit.bin    8 steps of haze × 16 groups: a lit window's colour
#   cityhaze.bin   for each half block of distance: the haze, twice in a word: a wall's, then 48 of its mirror's, 48 of the street's
#   seasky.bin     320 × 128: the stars over the sea
#   sealines.bin   for the sea's two moods: 180 lines × 3 colours, as sky.bin; from line 128 it is the water
#   sun.bin        56 × 56: the sun's disc
#   metal.bin      256 × 256: what the drops mirror: for each slope up (row 128: none, 42 more: as at a drop's edge) and
#                  across (0: none, 255: −1) a shade, 1–96
#   height.bin     24576 words: how high the metal stands where the drops' field is so strong (4096: in the middle of one)
#   moves.bin      for each drop: its radius, longs, and how it moves: 6 floats
#   cards.bin      the end's texts, 5 × 2 lines of 4 sprites, 64 × 16 each
#   sine.bin       256 bytes, −127–127
#   letters.bin    the title's letters, 22 × 26 each, colour TITLE
#   assets.i       their numbers
#   preview.png    the landscape from above (not used by the demo)
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'echovalley'))  # writes beside the demo
import math, random, struct, zlib

W, L = 256, 1024
rnd = random.Random(68)
tau = 2 * math.pi

def noise(cells):
    # smooth noise that goes round: cells across, four times as many along
    rows = cells * 4
    g = [[rnd.random() for _ in range(cells)] for _ in range(rows)]
    ease = lambda f: f * f * (3 - 2 * f)
    xs = [(int(x * cells / W), ease(x * cells / W % 1)) for x in range(W)]
    out = []
    for y in range(L):
        j, fy = int(y * rows / L), ease(y * rows / L % 1)
        a, b = g[j], g[(j + 1) % rows]
        line = [p * (1 - fy) + q * fy for p, q in zip(a, b)]
        out.append([line[i] * (1 - f) + line[(i + 1) % cells] * f for i, f in xs])
    return out

def path(v): return 128 + 30 * math.sin(tau * v / 512) + 16 * math.sin(tau * v * 3 / 1024 + 1.1) + 7 * math.sin(tau * v * 7 / 1024 + 2)

# ── The heights: ridges upon ridges, let down to a river ─────────────────────────
octaves = [noise(c) for c in (4, 8, 16, 32, 64)]
rough, ripple = noise(64), noise(32)
ridge = [[0.0] * W for _ in range(L)]
total, amp = 0.0, 1.0
for o, n in enumerate(octaves):
    for y in range(L):
        r, m = ridge[y], n[y]
        for x in range(W):
            t = (1 - abs(2 * m[x] - 1)) ** 1.6
            r[x] += amp * t * (1 if o == 0 else 0.35 + 0.65 * r[x] / total)
    total += amp; amp *= 0.5
low = min(map(min, ridge)); high = max(map(max, ridge))
WATER = 13
H = []
water = []
clamp = lambda v, a=0.0, b=1.0: a if v < a else b if v > b else v
for y in range(L):
    middle, wide = path(y), 9 + 7 * math.sin(tau * y * 5 / 1024 + .5) + 5 * math.sin(tau * y * 2 / 1024)
    line, wet = [], []
    for x in range(W):
        d = abs((x - middle + 128) % 256 - 128)
        up = clamp((d - wide) / 66); up = up * up * (3 - 2 * up)
        h = 8 + (ridge[y][x] - low) / (high - low) * up * 116 + rough[y][x] * 5 * up + 7 * clamp((d - wide * 0.7) / 9)
        wet.append(h < WATER + 0.6)
        line.append(WATER if wet[-1] else min(127.0, h))
    H.append(line); water.append(wet)

# ── The light: a low sun from the left, and the shadows it throws ────────────────
sx, sy, sz = -1.0, 0.35, 0.55
n = math.sqrt(sx * sx + sy * sy + sz * sz); sx, sy, sz = sx / n, sy / n, sz / n
S = 0.55
C = []
village, grain = [noise(16), noise(32)], noise(64)
for y in range(L):
    line = []
    for x in range(W):
        h = H[y][x]
        gx = (H[y][(x + 1) % W] - H[y][x - 1]) / 2
        gy = (H[(y + 1) % L][x] - H[y - 1][x]) / 2
        lamb = clamp((-gx * S * sx - gy * S * sy + sz) / math.sqrt(1 + (gx * S) ** 2 + (gy * S) ** 2))
        lit, rise = 1.0, sz / abs(sx) / S * 0.75
        for t in range(1, 70):                                  # (up towards the sun: is the ground over the ray?)
            over = H[int(y + sy / abs(sx) * t) % L][x - t] - (h + t * rise)
            if over > 0:
                lit = min(lit, clamp(1 - over / 3))
                if lit <= 0: break
        light = lamb * (0.15 + 0.85 * lit) + 0.10 * h / 127 + 0.05 * grain[y][x]
        c = int(clamp(light * 24, 0, 21))
        if water[y][x]: c = 22 + int(y * 0.5 + ripple[y][x] * 9 + grain[y][x] * 3) % 4
        elif h < 44 and math.hypot(gx, gy) < 2.2 and rnd.random() < clamp((village[0][y][x] * village[1][y][x] - 0.42) * 1.6, 0, 0.35):
            c = 26 + rnd.randrange(4)
        line.append(c)
    C.append(line)
open('heights.bin', 'wb').write(b''.join(bytes(int(h) for h in line) for line in H))
open('colours.bin', 'wb').write(b''.join(map(bytes, C)))

# ── The moods ────────────────────────────────────────────────────────────────────
def ramp(points, n):
    out = []
    for i in range(n):
        t = i / (n - 1)
        for (a, ca), (b, cb) in zip(points, points[1:]):
            if t <= b:
                f = (t - a) / (b - a); out.append(tuple(p + (q - p) * f for p, q in zip(ca, cb))); break
    return out
LINES = 124
MOODS = [
    dict(land=ramp([(0, (16, 10, 34)), (.35, (58, 26, 74)), (.6, (150, 54, 82)), (.82, (238, 122, 72)), (1, (255, 214, 150))], 22),
         water=[(52, 30, 84), (66, 36, 94), (88, 46, 102), (66, 36, 94)], dark=(96, 48, 70), lit=(255, 206, 120), haze=(236, 118, 92),
         sky=ramp([(0, (14, 10, 40)), (.35, (58, 26, 92)), (.62, (168, 52, 104)), (.85, (244, 120, 84)), (1, (255, 196, 120))], LINES),
         sun=ramp([(0, (255, 244, 200)), (.35, (255, 232, 170)), (.75, (255, 170, 110)), (1, (244, 110, 96))], LINES), star=0.12),
    dict(land=ramp([(0, (4, 6, 18)), (.4, (14, 24, 52)), (.75, (52, 86, 130)), (1, (170, 210, 232))], 22),
         water=[(8, 16, 40), (14, 26, 58), (26, 46, 84), (14, 26, 58)], dark=(60, 40, 34), lit=(255, 190, 96), haze=(26, 44, 84),
         sky=ramp([(0, (2, 3, 12)), (.5, (6, 12, 36)), (.85, (20, 38, 78)), (1, (40, 70, 116))], LINES),
         sun=ramp([(0, (226, 236, 250)), (1, (150, 176, 214))], LINES), star=0.9),
]
# the cave: blue rock, and the lights of its gates; at its end the evening's light
rock = ramp([(0, (5, 6, 16)), (.4, (26, 30, 62)), (.75, (76, 92, 138)), (1, (176, 206, 226))], 22)
MOODS += [
    dict(land=rock, water=rock[:4], dark=[(30, 130, 150), (50, 90, 190), (110, 70, 190), (170, 60, 140)], lit=(200, 250, 255), haze=(6, 4, 16)),
    dict(land=[tuple(p * f for p, f in zip(c, (1.25, 0.95, 0.85))) for c in rock], water=rock[:4], dark=[(190, 130, 90), (190, 100, 80), (180, 90, 100), (200, 120, 60)], lit=(255, 250, 220), haze=(255, 190, 120)),
]
# the city: dark walls in a violet haze; at dawn it is rose
CITY = ['WALL', 'WALL2', 'EDGE', 'GLASS', 'SHOP1', 'SHOP2', 'ROOF', 'ROAD', 'RIPPLE', 'MOON1', 'MOON2', 'BEACON', 'SPARE1', 'SPARE2']
WINDOW = len(CITY)
def city(haze, sky, sun, star, f, road):
    base = [(20, 18, 38), (28, 24, 50), (42, 36, 70), (12, 14, 30), (236, 60, 144), (60, 196, 226), (14, 12, 28), road, tuple(c * 1.5 + 8 for c in road), (112, 100, 150), (214, 204, 226), (255, 40, 40), (0, 0, 0), (0, 0, 0)]
    return dict(all=[tuple(a + (b - a) * f for a, b in zip(c, haze)) if i not in (4, 5, 10, 11) else c for i, c in enumerate(base)] + [tuple(a + (b - a) * f for a, b in zip((26, 28, 54), haze))] * 16,
                lit=(255, 255, 255), haze=haze, sky=sky, sun=sun, star=star)
MOODS += [
    city((74, 42, 100), ramp([(0, (5, 5, 20)), (.4, (16, 13, 44)), (.7, (44, 28, 78)), (.86, (78, 44, 102)), (1, (96, 52, 108))], LINES), ramp([(0, (250, 244, 232)), (1, (226, 206, 226))], LINES), 0.9, 0, (12, 10, 26)),
    city((226, 128, 116), ramp([(0, (40, 34, 86)), (.4, (110, 62, 116)), (.7, (206, 110, 114)), (.86, (250, 168, 122)), (1, (255, 196, 140))], LINES), ramp([(0, (255, 240, 226)), (1, (255, 214, 190))], LINES), 0.1, .22, (70, 44, 78)),
]
# the sea: 96 shades of metal, the same as mirrored in the water, and the water's own
def fade(points, t):
    t = max(0, min(1, t))
    for (a, ca), (b, cb) in zip(points, points[1:]):
        if t <= b: return tuple(p + (q - p) * (t - a) / (b - a) for p, q in zip(ca, cb))
    return points[-1][1]
METALS, SEA_LINE = 96, 128
def sea(metal, water, sun_mirror, glint, sky, low, sun, star):
    shades = [fade(metal, i / (METALS - 1)) for i in range(METALS)]
    mirrored = [tuple(a + (b - a) * .42 for a, b in zip(c, water)) for c in shades]
    rest = [sun_mirror, glint, (255, 244, 224), (176, 150, 158), (104, 82, 112), tuple(c * .6 for c in water)]          # (… the texts, and what is dark round them)
    lines = []
    for y in range(180):
        if y < SEA_LINE: c = fade(sky, y / SEA_LINE)
        else:
            d = y - SEA_LINE
            c = tuple(a + (b - a) * .36 for a, b in zip(fade(sky, 1 - d * 2.2 / SEA_LINE), water)) if d else low
        lines.append((c, fade(sun, y / SEA_LINE), tuple(a + (b - a) * star * max(0, 1 - y / SEA_LINE) for a, b in zip(c, (255, 255, 255)))))
    return dict(all=shades + mirrored + rest + [(0, 0, 0)] * (240 - 2 * METALS - len(rest)), lit=(255, 255, 255), haze=(0, 0, 0), lines=lines)
MOODS += [
    sea([(0, (8, 8, 26)), (.2, (30, 22, 66)), (.4, (92, 44, 104)), (.6, (190, 84, 110)), (.78, (250, 150, 110)), (.92, (255, 220, 170)), (1, (255, 252, 240))], (20, 16, 54), (238, 140, 110), (250, 172, 120),
        [(0, (10, 10, 34)), (.45, (38, 26, 76)), (.75, (120, 58, 110)), (.92, (226, 120, 108)), (1, (255, 190, 130))], (255, 214, 160), [(0, (255, 236, 180)), (.6, (255, 214, 140)), (1, (255, 120, 90))], .25),
    sea([(0, (4, 5, 18)), (.2, (12, 16, 46)), (.4, (30, 42, 92)), (.6, (74, 92, 148)), (.78, (146, 160, 204)), (.92, (214, 220, 240)), (1, (255, 255, 255))], (8, 10, 34), (120, 70, 90), (90, 70, 110),
        [(0, (3, 4, 16)), (.45, (8, 10, 34)), (.75, (22, 20, 58)), (.92, (54, 36, 82)), (1, (96, 56, 96))], (130, 84, 116), [(0, (255, 200, 150)), (1, (210, 80, 80))], .9),
]
rgb = lambda c: struct.pack('>I', 0xFF000000 | min(255, int(c[0])) << 16 | min(255, int(c[1])) << 8 | min(255, int(c[2])))
mix = lambda a, b, f: tuple(p + (q - p) * f for p, q in zip(a, b))
with open('palettes.bin', 'wb') as f:
    for m in MOODS:
        base = m['all'] if 'all' in m else m['land'] + m['water'] + (m['dark'] if isinstance(m['dark'], list) else [m['dark']] * 4)
        if len(base) == 240: f.write(b''.join(map(rgb, base)))                      # (the sea's: no haze)
        else:
            for haze in range(8): f.write(b''.join(rgb(mix(c, m['haze'], haze / 7 * 0.96)) for c in base))
        f.write(b''.join(rgb(mix(m['lit'], m['haze'], haze / 7 * 0.8)) for haze in range(8)))
with open('sky.bin', 'wb') as f:
    for m in MOODS[:2] + MOODS[4:6]:
        for y in range(LINES): f.write(rgb(m['sky'][y]) + rgb(m['sun'][min(LINES - 1, max(0, (y - (40 if 'land' in m else 16)) * 2))]) + rgb(mix(m['sky'][y], (255, 255, 255), m['star'] * (1 - y / LINES))))

# the sky's picture: the sun in its middle, the stars round it
SUN, STAR, TITLE = 241, 242, 243
SKY_W = 640
pic = [[0] * SKY_W for _ in range(LINES)]
for _ in range(320):
    x, y = rnd.randrange(SKY_W), int(rnd.random() ** 1.3 * 104)
    pic[y][x] = STAR
for y in range(LINES):
    for x in range(SKY_W):
        if (x - SKY_W // 2) ** 2 + (y - 86) ** 2 <= 31 ** 2: pic[y][x] = SUN
open('skypic.bin', 'wb').write(b''.join(map(bytes, pic)))

pic = [[0] * SKY_W for _ in range(LINES)]
sky_rnd = random.Random(7)
for _ in range(260): pic[int(sky_rnd.random() ** 1.3 * 90)][sky_rnd.randrange(SKY_W)] = STAR
for y in range(LINES):
    for x in range(SKY_W):
        if (x + .5 - SKY_W // 2) ** 2 + (y - 38) ** 2 <= 20.5 ** 2: pic[y][x] = SUN
open('citysky.bin', 'wb').write(b''.join(map(bytes, pic)))

open('path.bin', 'wb').write(b''.join(struct.pack('>H', int(path(v % L) * 256)) for v in range(L + 32)))

# the distances: each a little farther than the one before
z, slices = 9.0, b''
count = 0
while z < 250:
    haze = round(min(1, max(0, (z - 25) / 215)) ** 1.25 * 7)
    slices += struct.pack('>IIHH', int(z * 256), int(88 / z * 65536), haze * 30, int(z)); count += 1
    z *= 1.055
open('slices.bin', 'wb').write(slices)

# ── The cave ─────────────────────────────────────────────────────────────────────
ROUND = 160
rnd = random.Random(1968)
def round_noise(a, b):
    # smooth noise on the wall: a cells round, b along, both going round
    g = [[rnd.random() for _ in range(a)] for _ in range(b)]
    ease = lambda f: f * f * (3 - 2 * f)
    out = []
    for y in range(256):
        j, fy = y * b // 256, ease(y * b / 256 % 1)
        line = [p * (1 - fy) + q * fy for p, q in zip(g[j], g[(j + 1) % b])]
        out.append([line[x * a // ROUND] * (1 - ease(x * a / ROUND % 1)) + line[(x * a // ROUND + 1) % a] * ease(x * a / ROUND % 1) for x in range(ROUND)])
    return out
layers = [(round_noise(5, 8), 1.0), (round_noise(10, 16), .4), (round_noise(20, 32), .12)]
wall = [[0.0] * ROUND for _ in range(256)]
for n, amp in layers:
    for y in range(256):
        for x in range(ROUND): wall[y][x] += amp * (1 - abs(2 * n[y][x] - 1)) ** 1.4
low, high = min(map(min, wall)), max(map(max, wall))
wall = [[(h - low) / (high - low) * 56 for h in line] for line in wall]
colours = []
for y in range(256):
    line = []
    for x in range(ROUND):
        h = wall[y][x]
        along = wall[(y + 1) % 256][x] - wall[y - 1][x]                 # (lit from ahead, and a little from one side)
        across = wall[y][(x + 1) % ROUND] - wall[y][x - 1]
        light = 0.26 + along * 0.055 + across * 0.030 + h * 0.0055 + (rnd.random() - .5) * 0.03
        c = int(clamp(light * 22, 0, 21))
        line.append(c)
    colours.append(line)
open('rock.bin', 'wb').write(b''.join(bytes(int(h) for h in line) * 2 for line in wall))
open('rockcol.bin', 'wb').write(b''.join(map(bytes, colours)))
open('ringhaze.bin', 'wb').write(b''.join(struct.pack('>H', round(min(1, max(0, (z * 8 + 4 - 9) / 170)) ** 0.75 * 7) * 30 * 0x0101) for z in range(32)))
open('bends.bin', 'wb').write(b''.join(struct.pack('>h', round(a * math.cos(tau * x / ROUND))) for a in range(96) for x in range(ROUND * 2)))

# ── The city ─────────────────────────────────────────────────────────────────────
rnd = random.Random(1984)
WALL, WALL2, EDGE, GLASS, SHOP1, SHOP2 = range(6)
blocks = []
for z in range(32):
    for x in range(32):
        if x < 2 or x % 5 == 1 or z % 6 == 0: blocks.append(0); continue            # the avenue, two wide, and the streets
        h = rnd.choice([.625, .75, 1, 1.25, 1.5, 1.75]) * (1 if min(x, 33 - x) < 4 else 1.25)
        if rnd.random() < .16: h = rnd.uniform(2.6, 3.8)
        blocks.append(min(31, round(h * 8)) | rnd.randrange(4) << 6)
open('city.bin', 'wb').write(bytes(blocks))
def facade(t):
    r = random.Random(100 + t)
    g = [[WALL if t % 2 else WALL2] * 256 for _ in range(64)]
    pw, ww, ph, wh = [(8, 5, 8, 4), (6, 3, 9, 5), (4, 2, 8, 5), (16, 13, 8, 3), (8, 4, 10, 6), (5, 3, 7, 4), (10, 8, 8, 4), (6, 4, 12, 8)][t]     # windows: how far apart and how big
    for u0 in range(64 % pw // 2, 64 - pw + 1, pw):
        for v0 in range(12, 256 - ph + 1, ph):
            c = WINDOW + r.randrange(16) if r.random() < .62 else GLASS
            for u in range(u0 + (pw - ww) // 2, u0 + (pw - ww) // 2 + ww): g[u][v0:v0 + wh] = [c] * wh
    for u in range(64):                                                             # at the street: shops
        sign = [SHOP1, SHOP2, GLASS][(u // 16 + t) % 3]
        g[u][:10] = [EDGE] + [sign if 2 < u % 16 < 14 and v < 7 else EDGE for v in range(1, 10)]
        if u in (0, 63): g[u] = [EDGE] * 256
    return g
def smaller(a):
    out = []
    for u in range(len(a) // 2):
        col = []
        for v in range(len(a[0]) // 2):
            q = [a[2 * u][2 * v], a[2 * u + 1][2 * v], a[2 * u][2 * v + 1], a[2 * u + 1][2 * v + 1]]
            w = [c for c in q if c >= WINDOW]
            col.append(w[0] if len(w) >= 2 else sorted(q)[1])
        out.append(col)
    return out
with open('facades.bin', 'wb') as f:
    for t in range(8):
        g = facade(t)
        for level in range(4):
            f.write(b''.join(bytes(c + 1 for c in col) for col in g))
            g = smaller(g)
LIT = [(255, 206, 120), (255, 178, 84), (255, 226, 170), (255, 150, 70), (255, 214, 140), (210, 230, 255), (255, 190, 110), (150, 220, 255),
       (255, 170, 90), (255, 236, 200), (255, 200, 100), (255, 120, 150), (255, 216, 150), (255, 184, 96), (190, 240, 240), (255, 204, 130)]
open('citylit.bin', 'wb').write(b''.join(rgb(mix(c, MOODS[4]['haze'], haze / 7 * .6)) for haze in range(8) for c in LIT))
step = lambda d, more, much: min(7, int(d / 2 * much + more)) * 30 * 0x0101
open('cityhaze.bin', 'wb').write(b''.join(struct.pack('>H', step(d + .5, more, much)) for more, much in ((0, .36), (3, .36), (1, .36)) for d in range(48)))
open('sine.bin', 'wb').write(b''.join(struct.pack('b', round(127 * math.sin(tau * i / 256))) for i in range(256)))

# ── The sea ──────────────────────────────────────────────────────────────────────
open('sealines.bin', 'wb').write(b''.join(rgb(c) for m in MOODS[6:8] for line in m['lines'] for c in line))
sky_rnd = random.Random(99)
pic = [[0] * 320 for _ in range(SEA_LINE)]
for _ in range(190): pic[int(sky_rnd.random() ** 1.2 * 100)][sky_rnd.randrange(320)] = STAR
open('seasky.bin', 'wb').write(b''.join(map(bytes, pic)))
open('sun.bin', 'wb').write(bytes(SUN if (x - 27.5) ** 2 + (y - 27.5) ** 2 <= 26.5 ** 2 else 0 for y in range(56) for x in range(56)))
def mirrored(sx, sy):
    # what a drop mirrors where it slopes so: the night behind us, the last light behind the drops, and a lamp up to the left
    r = math.hypot(sx, sy)
    k = .985 / (1 + r ** 5) ** .2
    nx, ny = sx * k, sy * k
    nz = math.sqrt(max(0, 1 - nx * nx - ny * ny))
    rx, up, rz = 2 * nz * nx, -2 * nz * ny, 2 * nz * nz - 1
    ahead = clamp((.55 - rz) / 1.1)
    if up >= 0: t = (.40 + .46 * ahead) * math.exp(-up * (3.4 - 1.2 * ahead)) + .10 + .10 * ahead * (1 - up)
    else: t = (.32 + .42 * ahead) * math.exp(up * 3.0) + .12
    t += .16 * math.exp(-(up * 14) ** 2) * (.6 + ahead)
    s = max(0, rx * -.52 + up * .66 + rz * .54)
    return clamp(t + .95 * s ** 40 + .16 * s ** 6)
SLOPE = 42                                                                          # steps in the table: a slope as at a drop's edge
open('metal.bin', 'wb').write(bytes(1 + round(mirrored(((x + 128) % 256 - 128) / -SLOPE, (y - 128) / -SLOPE) * (METALS - 1)) for y in range(256) for x in range(256)))
STRONG, EDGE_AT = 4096, .30
height = lambda f: math.sqrt(f) if f < .55 else math.sqrt(.55) * (1 + .5 * math.log(f / .55))
HEIGHT = 8 * SLOPE * 52 / 1.35 / 2            # (so that two lines' difference is 8 · SLOPE at the edge of a drop 52 wide)
open('height.bin', 'wb').write(b''.join(struct.pack('>H', round(height(f / STRONG) * HEIGHT)) for f in range(24576)))
drops = []
for i, r in enumerate((58, 52, 48, 44, 40, 54)):
    drops.append(struct.pack('>L6f', r, .0050 + .0009 * i, i * 2.4, .0068 - .0006 * i, i * 1.7, 92 - 6 * i, 27 - i))
open('moves.bin', 'wb').write(b''.join(drops))
CARDS = [('A DEMO FOR NOVA 68', 'ECHO VALLEY'), ('EVERY FRAME DRAWN BY', 'A 68040 AT 100 MHZ'), ('MUSIC PLAYED BY', "THE ROM'S TRACKER"),
         ('YOU HAVE SEEN', 'VALLEY CAVE CITY SEA'), ('THANK YOU', 'FOR WATCHING')]
# letters of straight lines, in a box 8 × 10
FONT = {
    'A': '0a03 0350 5083 838a 0686', 'B': '000a 0060 6082 8283 8365 0565 6587 8788 886a 0a6a', 'C': '8000 000a 0a8a', 'D': '000a 0050 5083 8387 875a 0a5a', 'E': '8000 000a 0a8a 0565', 'F': '8000 000a 0565',
    'G': '8000 000a 0a8a 8a85 8545', 'H': '000a 808a 0585', 'I': '404a', 'K': '000a 8005 058a', 'L': '000a 0a8a', 'M': '0a00 0045 4580 808a', 'N': '0a00 008a 8a80', 'O': '0080 808a 8a0a 0a00',
    'P': '0a00 0080 8085 8505', 'R': '0a00 0080 8085 8505 458a', 'S': '8000 0005 0585 858a 8a0a', 'T': '0080 404a', 'U': '000a 0a8a 8a80', 'V': '004a 4a80', 'W': '002a 2a44 446a 6a80', 'X': '008a 800a', 'Y': '0045 4580 454a', 'Z': '0080 800a 0a8a',
    '0': '0080 808a 8a0a 0a00', '1': '2240 404a', '4': '6a60 6007 0787', '6': '8000 000a 0a8a 8a85 8505', '8': '0080 808a 8a0a 0a00 0585', "'": '4042',
}
TEXT = 1 + 2 * METALS + 2
def line(text, w, h, apart):
    g = [[-9.0] * 256 for _ in range(16)]
    at = (256 - (len(text) * (w + apart) - apart)) // 2
    for ch in text:
        for a in FONT.get(ch, '').split():
            x0, y0, x1, y1 = [int(c, 16) for c in a]
            x0, x1, y0, y1 = at + x0 * w / 8, at + x1 * w / 8, 2 + y0 * h / 10, 2 + y1 * h / 10
            n = (x1 - x0) ** 2 + (y1 - y0) ** 2
            for y in range(16):
                for x in range(max(0, int(min(x0, x1)) - 3), min(256, int(max(x0, x1)) + 5)):
                    f = clamp(((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / n)
                    g[y][x] = max(g[y][x], 1.12 - math.hypot(x - x0 - f * (x1 - x0), y - y0 - f * (y1 - y0)))
        at += w + apart
    return b''.join(bytes(TEXT if v > .72 else TEXT + 1 if v > .42 else TEXT + 2 if v > .18 else TEXT + 3 if v > -1.0 else 0 for v in row[x:x + 64]) for x in range(0, 256, 64) for row in g)     # (a sprite's 64 at a time)
open('cards.bin', 'wb').write(b''.join(line(a, 5, 6, 3) + line(b, 7, 10, 4) for a, b in CARDS))

# the title: thin letters, drawn with lines
GW, GH = 22, 26
STROKES = {
    'E': [((3, 3), (18, 3)), ((3, 3), (3, 22)), ((3, 12), (15, 12)), ((3, 22), (18, 22))],
    'C': [((18, 3), (3, 3)), ((3, 3), (3, 22)), ((3, 22), (18, 22))],
    'H': [((3, 3), (3, 22)), ((18, 3), (18, 22)), ((3, 12), (18, 12))],
    'O': [((3, 3), (18, 3)), ((3, 3), (3, 22)), ((18, 3), (18, 22)), ((3, 22), (18, 22))],
    'V': [((3, 3), (10, 22)), ((18, 3), (11, 22))],
    'A': [((10, 3), (3, 22)), ((11, 3), (18, 22)), ((6, 15), (15, 15))],
    'L': [((3, 3), (3, 22)), ((3, 22), (17, 22))],
    'Y': [((3, 3), (10, 12)), ((18, 3), (11, 12)), ((10, 12), (10, 22)), ((11, 12), (11, 22))],
}
letters = b''
for ch in 'ECHOVALY':
    g = [[0] * GW for _ in range(GH)]
    for (x0, y0), (x1, y1) in STROKES[ch]:
        steps = 4 * max(abs(x1 - x0), abs(y1 - y0))
        for i in range(steps + 1):
            x, y = round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)
            g[y][x] = TITLE
            if y0 == y1: g[y + 1][x] = TITLE                    # (two pixels thick)
            else: g[y][x + 1] = TITLE
    letters += b''.join(map(bytes, g))
open('letters.bin', 'wb').write(letters)

with open('assets.i', 'w') as f:
    f.write('; made by tools/assets/examples/asm/echovalley/make_assets.py\n')
    for name, v in [('CC_' + c, i) for i, c in enumerate(CITY)] + [('CC_WINDOW', WINDOW)] + [('METALS', METALS), ('SEA_LINE', SEA_LINE), ('METAL_EDGE', round(height(EDGE_AT) * HEIGHT)), ('METAL_STRONG', STRONG), ('CARDS', len(CARDS)), ('SLICES', count), ('ROUND', ROUND), ('SKY_LINES', LINES), ('SKY_W', SKY_W), ('C_SUN', SUN), ('C_STAR', STAR), ('C_TITLE', TITLE), ('LETTER_W', GW), ('LETTER_H', GH)]:
        f.write(f'{name:<16}equ     {v}\n')

def png(path, w, h, pixels):
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(pixels, 9)) + chunk(b'IEND', b''))
m = MOODS[0]; base = [tuple(map(int, c)) for c in m['land'] + m['water'] + [m['lit']] * 4]
png('preview.png', L // 2, W, b''.join(b'\0' + b''.join(bytes(base[C[y][x]]) for y in range(0, L, 2)) for x in range(W)))
print(f'{count} slices, heights to {int(max(map(max, H)))}, {sum(map(sum, water)) * 100 // (W * L)} % water')
