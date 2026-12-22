# Makes Echo Valley's landscape, colours and tables:  python3 tools/assets/examples/asm/echovalley/make_assets.py
# (half a minute; the same each time)
#
#   heights.bin    the landscape, 256 across (it goes round) × 1024 along the valley (it goes round too): a byte each, 0–127
#   colours.bin    what is there, a byte each: 0–21 the ground from shadow to light, 22–25 water, 26–29 a village's light
#   palettes.bin   for each mood (dusk, night, the cave, its end): 240 colours, the 30 above in 8 steps of haze, then 8 of a light that is lit
#   sky.bin        for each mood: 124 lines × 3 colours: the sky, the sun (or the moon), a star
#   skypic.bin     640 × 124: the sky (0), the sun's disc and the stars
#   path.bin       where the valley's middle is, 1024 words 8.8, and the first few once more
#   slices.bin     the distances the ground is drawn at, from the nearest: distance 8.8.l, 88 / distance 16.16.l, haze.w, whole distance.w
#   rock.bin       the cave's wall, 160 round (and the same once more beside it) × 256 along, which goes round: how far in it
#                  reaches, 0–70
#   rockcol.bin    … and its colours, 160 × 256: 0–21 the rock, 22–25 a vein
#   rings.bin      the distances the cave is drawn at, as slices.bin but for a radius: 88 / 3 / distance
#   bends.bin      96 × 320 words: a cosine once round (twice over), 0–95 high: a ring moved to one side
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
# the cave: blue rock with veins of fire, and the lights of its gates; at its end the evening's light
rock = ramp([(0, (5, 6, 16)), (.4, (26, 30, 62)), (.75, (76, 92, 138)), (1, (176, 206, 226))], 22)
veins = [(70, 30, 66), (120, 44, 70), (190, 84, 74), (120, 44, 70)]
MOODS += [
    dict(land=rock, water=veins, dark=(40, 110, 150), lit=(190, 255, 245), haze=(6, 4, 16)),
    dict(land=[tuple(p * f for p, f in zip(c, (1.25, 0.95, 0.85))) for c in rock], water=veins, dark=(150, 90, 100), lit=(255, 250, 220), haze=(255, 190, 120)),
]
rgb = lambda c: struct.pack('>I', 0xFF000000 | min(255, int(c[0])) << 16 | min(255, int(c[1])) << 8 | min(255, int(c[2])))
mix = lambda a, b, f: tuple(p + (q - p) * f for p, q in zip(a, b))
with open('palettes.bin', 'wb') as f:
    for m in MOODS:
        base = m['land'] + m['water'] + [m['dark']] * 4
        for haze in range(8): f.write(b''.join(rgb(mix(c, m['haze'], haze / 7 * 0.96)) for c in base))
        f.write(b''.join(rgb(mix(m['lit'], m['haze'], haze / 7 * 0.8)) for haze in range(8)))
with open('sky.bin', 'wb') as f:
    for m in MOODS[:2]:
        for y in range(LINES): f.write(rgb(m['sky'][y]) + rgb(m['sun'][min(LINES - 1, max(0, (y - 40) * 2))]) + rgb(mix(m['sky'][y], (255, 255, 255), m['star'] * (1 - y / LINES))))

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
layers = [(round_noise(5, 8), 1.0), (round_noise(10, 16), .5), (round_noise(20, 32), .2), (round_noise(40, 64), .06)]
wall = [[0.0] * ROUND for _ in range(256)]
for n, amp in layers:
    for y in range(256):
        for x in range(ROUND): wall[y][x] += amp * (1 - abs(2 * n[y][x] - 1)) ** 1.4
low, high = min(map(min, wall)), max(map(max, wall))
wall = [[(h - low) / (high - low) * 70 for h in line] for line in wall]
seam = round_noise(8, 12)
colours = []
for y in range(256):
    line = []
    for x in range(ROUND):
        h = wall[y][x]
        along = wall[(y + 1) % 256][x] - wall[y - 1][x]                 # (lit from ahead, and a little from one side)
        across = wall[y][(x + 1) % ROUND] - wall[y][x - 1]
        light = 0.30 + along * 0.050 + across * 0.030 + h * 0.0050 + (rnd.random() - .5) * 0.04
        c = int(clamp(light * 22, 0, 21))
        if abs(seam[y][x] - 0.5) < 0.009: c = 22 + (y // 3) % 4
        line.append(c)
    colours.append(line)
open('rock.bin', 'wb').write(b''.join(bytes(int(h) for h in line) * 2 for line in wall))
open('rockcol.bin', 'wb').write(b''.join(map(bytes, colours)))
z, rings, ring_count = 9.0, b'', 0
while z < 250:
    haze = round(min(1, max(0, (z - 9) / 170)) ** 0.75 * 7)
    rings += struct.pack('>IIHH', int(z * 256), int(88 / 3 / z * 65536), haze * 30, int(z)); ring_count += 1
    z *= 1.085
open('rings.bin', 'wb').write(rings)
open('bends.bin', 'wb').write(b''.join(struct.pack('>h', round(a * math.cos(tau * x / ROUND))) for a in range(96) for x in range(ROUND * 2)))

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
    for name, v in (('SLICES', count), ('RINGS', ring_count), ('ROUND', ROUND), ('SKY_LINES', LINES), ('SKY_W', SKY_W), ('C_SUN', SUN), ('C_STAR', STAR), ('C_TITLE', TITLE), ('LETTER_W', GW), ('LETTER_H', GH)):
        f.write(f'{name:<16}equ     {v}\n')

def png(path, w, h, pixels):
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(pixels, 9)) + chunk(b'IEND', b''))
m = MOODS[0]; base = [tuple(map(int, c)) for c in m['land'] + m['water'] + [m['lit']] * 4]
png('preview.png', L // 2, W, b''.join(b'\0' + b''.join(bytes(base[C[y][x]]) for y in range(0, L, 2)) for x in range(W)))
print(f'{count} slices, {ring_count} rings, heights to {int(max(map(max, H)))}, {sum(map(sum, water)) * 100 // (W * L)} % water')
