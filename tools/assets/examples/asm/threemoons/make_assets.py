"""Three Moons: the pictures. Run: python3 tools/assets/examples/asm/threemoons/make_assets.py

Makes, in HD/examples/asm/threemoons:
  fighter.bin   every picture of a fighter, cut out, a byte a pixel (0 nothing, 1–47 see fighter.py)
  back.bin      the place, 640 × 360 RGB565
  sea.bin       the sea a little wider than the screen, for its waves, RGB565
  letters.bin   the letters, 18 × 18, and the big ones of the title, 56 × 56, a byte a pixel
  post0/1.bin   the lanterns' posts where they stand before the sea, 32 wide, RGB565
  marks.bin     the points (an empty one and three full), 16 × 16, and a blow's star, 4 of 32 × 32, a byte a pixel
  shadow.bin    the shadow under a fighter, RGB565
  bonus.bin     the bonus rounds' sprites: three moons and a firework with four lengths of fuse, 40 × 40, and
                sparks in five colours, 16 × 16, a byte a pixel
  mirror.bin    what the deck shows of them: a small shadow, 40 × 8, the moons and the firework, RGB565
  belts.bin     the seven belts, tied, 32 × 32, a byte a pixel
  assets.i      the tables: pictures, moves, colours
"""
import os
import re
import sys
from multiprocessing import Pool

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from fighter import draw, skeleton                       # noqa: E402
from moves import MOVES                                  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, *[os.pardir] * 5))
OUT = os.path.join(ROOT, 'HD', 'examples', 'asm', 'threemoons')
BOX = (-92, -16, 92, 142)
KEY = 0xF81F                                             # RGB565: not drawn

W, H = 640, 360
HORIZON, SHORE, FLOOR = 178, 258, 318                    # the sea from, to; where the feet stand
SEA_PAD = 8
POSTS = (30, 610)


def rgb565(a):
    a = np.clip(np.round(a), 0, 255).astype(int)
    out = ((a[..., 0] >> 3) << 11) | ((a[..., 1] >> 2) << 5) | (a[..., 2] >> 3)
    return np.where(out == KEY, KEY - 1, out).astype('>u2')


def dither(a):
    """A little ordered noise, so that RGB565's steps do not show."""
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
    m = np.tile(b, (a.shape[0] // 4 + 1, a.shape[1] // 4 + 1))[:a.shape[0], :a.shape[1]]
    return a + m[..., None] * np.array([8, 4, 8])


def ramp(stops, x):
    xs = [s[0] for s in stops]
    return np.stack([np.interp(x, xs, [s[1][k] for s in stops]) for k in range(3)], -1)


def noise(w, h, cell, seed):
    r = np.random.default_rng(seed)
    gw, gh = int(w / cell) + 3, int(h / cell) + 3
    g = r.random((gh, gw))
    y, x = np.mgrid[0:h, 0:w] / cell
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    return (g[yi, xi] * (1 - fx) + g[yi, xi + 1] * fx) * (1 - fy) + (g[yi + 1, xi] * (1 - fx) + g[yi + 1, xi + 1] * fx) * fy


def clouds(w, h, cell, seed, octaves=5):
    s, a, t = 0, 1.0, 0
    for i in range(octaves):
        s = s + noise(w, h, max(cell / 2 ** i, 1.5), seed + i) * a
        t += a
        a *= 0.5
    return s / t


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + np.asarray(b, float) * t


MOONS = [(438, 92, 60, (255, 226, 190), (196, 140, 150)), (150, 112, 21, (176, 240, 226), (70, 128, 150)), (258, 44, 11, (255, 170, 176), (150, 70, 110))]


def sky(w, h, x0=0):
    """The sky over the sea, HORIZON rows of it; X0: how far left of the screen it starts."""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x += x0
    a = ramp([(0, (16, 12, 48)), (50, (42, 24, 84)), (100, (104, 44, 116)), (140, (190, 80, 116)), (165, (244, 140, 104)), (HORIZON, (255, 190, 124))], y)
    r = np.random.default_rng(5)
    for _ in range(230):
        sx, sy = r.integers(0, w), int(r.random() ** 1.6 * 110)
        a[sy, sx] += (np.array([255, 240, 255]) - a[sy, sx]) * r.uniform(0.2, 0.95) * (1 - sy / 125)
    c = clouds(w, h, 90, 11)
    band = np.exp(-((y - 122) / 34) ** 2)
    c2 = clouds(w, h * 4, 120, 31)[::4][:h]              # long and low ones
    a = mix(a, (255, 168, 132), np.clip((c2 - 0.52) * 3.6, 0, 1) * band * 0.75)
    a = mix(a, (88, 40, 104), np.clip((c - 0.56) * 3.0, 0, 1) * np.exp(-((y - 70) / 42) ** 2) * 0.55)
    for mx, my, mr, light, dark in MOONS:
        d = np.hypot(x - mx, y - my)
        a = mix(a, light, np.exp(-np.maximum(d - mr, 0) / (mr * 0.75)) * 0.34)
        inside = np.clip(mr - d + 0.5, 0, 1)
        nx, ny = (x - mx) / mr, (y - my) / mr
        nz = np.sqrt(np.maximum(1 - nx * nx - ny * ny, 0))
        lit = np.clip(0.42 + 0.75 * (nx * 0.45 + ny * 0.25 + nz * 0.62), 0, 1)
        craters = clouds(w, h, max(mr * 0.55, 6), 71 + int(mr), 4)
        face = mix(np.broadcast_to(np.array(dark, float), a.shape), light, lit - np.clip((craters - 0.5) * 2.4, 0, 0.42))
        rr = np.random.default_rng(int(mr))
        for _ in range(16 if mr > 30 else 4):
            t, q = rr.uniform(0, 6.28), rr.uniform(0, 0.86)
            cx, cy, cr = mx + np.cos(t) * q * mr, my + np.sin(t) * q * mr, mr * rr.uniform(0.05, 0.15)
            e = np.hypot(x - cx, y - cy) / cr
            face = mix(face, dark, np.clip(1 - e, 0, 1) * 0.6)
            face = mix(face, (255, 250, 236), np.exp(-((e - 1.08) / 0.16) ** 2) * 0.35 * np.clip((x - cx + y - cy) / cr, 0, 1))
        a = mix(a, face, inside)
    # the mountains, three ranges, each paler the farther away it is
    for k, (base, high, cell, colour, seed) in enumerate(((170, 34, 80, (190, 92, 124), 3), (175, 28, 52, (126, 58, 112), 8), (178, 16, 34, (70, 36, 88), 14))):
        prof = clouds(w + 1, 2, cell, seed, 5)[0][:w]
        ridge = base - np.clip((prof - 0.34) * 2.6, 0, 1.1) * high * (0.45 + 0.55 * np.abs(np.sin((np.arange(w) + x0) * 0.0061 + seed)))
        t = np.clip(y - ridge[None, :], 0, 1)
        shade = np.broadcast_to(np.array(colour, float), a.shape) + ((y - ridge[None, :]) * 0.9)[..., None] * np.array([1.0, 0.7, 0.4])
        a = mix(a, shade, t)
    return a


def ring(a, x0=0):
    """The moon gate: a ring of old stone in the sea, the small green moon in it."""
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x += x0
    cx, cy, r1, r2 = 150, 122, 47, 61
    d = np.hypot(x - cx, y - cy)
    ang = np.arctan2(y - cy, x - cx)
    body = np.clip(r2 - d + 0.5, 0, 1) * np.clip(d - r1 + 0.5, 0, 1)
    t = (d - r1) / (r2 - r1)
    n = np.sin(t * np.pi)
    lit = 0.30 + 0.38 * np.clip(np.cos(ang - 0.05), 0, 1) * n + 0.30 * np.clip(-np.sin(ang) * (t - 0.5) * 2, 0, 1) + 0.24 * np.clip(-(t - 0.62) * 3 * np.cos(ang + np.pi), 0, 1)
    stones = np.abs(((ang / (2 * np.pi) * 22) % 1) - 0.5)
    lit -= np.clip((stones - 0.46) * 22, 0, 1) * 0.20
    lit += (clouds(w, h, 9, 55, 3) - 0.5) * 0.42
    stone = ramp([(0, (26, 16, 46)), (0.35, (74, 48, 88)), (0.7, (168, 112, 126)), (1, (255, 212, 178))], np.clip(lit, 0, 1))
    return mix(a, stone, body)


def lantern_light(a, px, x0=0, y0=0):
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(float)
    glow = np.exp(-np.hypot(x + x0 - px, (y + y0 - 190) * 0.9) / 34)
    return a + glow[..., None] * np.array([150, 84, 30])


def lantern_post(a, px):
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(float)
    post = np.clip(4.0 - np.abs(x - px) + 0.5, 0, 1) * (y > 158) * (y < SHORE + 14)
    a = mix(a, ramp([(-4, (30, 14, 34)), (0, (96, 52, 56)), (4, (44, 22, 42))], (x - px)), post)
    arm = np.clip(2.4 - np.abs(y - 163) + 0.5, 0, 1) * (np.abs(x - px) < 17)
    a = mix(a, (70, 36, 48), arm)
    e = np.hypot((x - px) / 12.5, (y - 190) / 17)
    paper = ramp([(0, (255, 246, 196)), (0.6, (255, 196, 96)), (1, (214, 92, 44))], np.clip(e, 0, 1))
    paper = paper * (1 - 0.16 * (np.sin(y * 1.55) > 0.55))[..., None]
    a = mix(a, paper, np.clip((1 - e) * 12, 0, 1))
    for yy in (173, 207):
        a = mix(a, (52, 24, 36), np.clip(2.2 - np.abs(y - yy) + 0.5, 0, 1) * (np.abs(x - px) < 7.5))
    return a


def place():
    pad = SEA_PAD
    full = np.zeros((H, W + 2 * pad, 3))
    top = ring(sky(W + 2 * pad, HORIZON, -pad), -pad)
    full[:HORIZON] = top
    # the sea: the sky upside down, drawn out and broken by waves
    y, x = np.mgrid[HORIZON:SHORE, 0:W + 2 * pad].astype(float)
    depth = (y - HORIZON) / (SHORE - HORIZON)
    r = clouds(W + 2 * pad, (SHORE - HORIZON) * 5, 26, 90, 4)[::5]
    ripple = (r - 0.5) * (4 + 30 * depth)
    sy = np.clip(HORIZON - 1 - (y - HORIZON) * 1.75 + ripple * 0.9, 0, HORIZON - 1).astype(int)
    sx = np.clip(x + ripple * 1.1 + np.sin(y * 1.9) * (0.6 + 2.2 * depth), 0, W + 2 * pad - 1).astype(int)
    sea = top[sy, sx] * np.array([0.60, 0.62, 0.80]) + np.array([4, 8, 26])
    sea = mix(sea, (24, 22, 66), 0.12 + 0.34 * depth)
    mx = MOONS[0][0] + pad
    glit = clouds(W + 2 * pad, (SHORE - HORIZON) * 7, 13, 44, 3)[::7]
    path = np.exp(-((x - mx) / (20 + 60 * depth)) ** 2)
    sea = mix(sea, (255, 226, 180), np.clip((glit - 0.52 + 0.16 * path) * 6, 0, 1) * path * 0.85)
    sea = mix(sea, (255, 206, 150), np.clip((glit - 0.64) * 6, 0, 1) * 0.35 * (1 - depth * 0.6))
    sea[0] = sea[0] * 0.55 + np.array([255, 190, 140]) * 0.35
    full[HORIZON:SHORE] = sea
    # the deck: planks towards the point where all lines meet
    y, x = np.mgrid[SHORE:H, 0:W + 2 * pad].astype(float)
    x -= pad
    dist = (y - HORIZON + 26) / (H - HORIZON + 26)
    u = (x - W / 2) / dist / 46.0
    plank = np.floor(u)
    rr = np.random.default_rng(9).random(400)
    tone = rr[(plank.astype(int) + 200) % 400]
    grain = clouds(W * 2, 200, 7, 21, 4)
    gx = np.clip((u * 23).astype(int) % (W * 2), 0, W * 2 - 1)
    gy = np.clip((9.0 / dist * 9).astype(int) % 200, 0, 199)
    g = grain[gy, gx]
    lit = 0.30 + 0.16 * (tone - 0.5) + 0.34 * (g - 0.5) + 0.20 * (y - SHORE) / (H - SHORE)
    lit += 0.42 * np.exp(-((x - MOONS[0][0]) / (90 + 120 * (dist - 0.5))) ** 2) * (1.05 - (y - SHORE) / (H - SHORE))
    for px in POSTS:
        lit += 0.42 * np.exp(-np.hypot((x - px) / 90, (y - SHORE - 6) / 40))
    gap = np.minimum(u - plank, 1 - (u - plank)) * 46 * dist
    lit -= np.clip(1.3 - gap, 0, 1) * 0.42
    lit -= np.clip(1.5 - np.abs(((dist * 7.3 + tone * 3) % 1.0) - 0.02) * 60, 0, 1) * 0.22
    deck = ramp([(0, (16, 8, 26)), (0.3, (70, 36, 52)), (0.6, (150, 82, 70)), (0.85, (230, 150, 104)), (1.1, (255, 214, 160))], np.clip(lit, 0, 1.1))
    edge = (y < SHORE + 3)
    deck = np.where(edge[..., None], ramp([(0, (255, 196, 140)), (3, (110, 60, 66))], y - SHORE) * 0.8, deck)
    front = np.clip((y - 350) / 2, 0, 1)
    deck = mix(deck, (12, 6, 22), front * 0.92)
    full[SHORE:] = deck
    a = full[:, pad:pad + W]
    lit = full[HORIZON:SHORE]
    for px in POSTS:
        a = lantern_light(a, px)
        lit = lantern_light(lit, px, -pad, HORIZON)
    # what stands before the sea is drawn over its waves: the posts, on nothing
    bare = np.full_like(a, -1000.0)
    for px in POSTS:
        a, bare = lantern_post(a, px), lantern_post(bare, px)
    posts = [np.where((bare[HORIZON:SHORE, px - 16:px + 16].min(-1) < 0)[..., None], np.nan, bare[HORIZON:SHORE, px - 16:px + 16]) for px in POSTS]
    return a, lit, posts


def ramp_n(stops, n):
    s = np.array(stops, float)
    x = np.linspace(0, len(s) - 1, n)
    i = np.minimum(x.astype(int), len(s) - 2)
    return s[i] + (s[i + 1] - s[i]) * (x - i)[:, None]


def colours(gi, belt, skin, hair):
    t = np.zeros((48, 3))
    t[1:17], t[17:25], t[25:39], t[39:46] = ramp_n(gi, 16), ramp_n(belt, 8), ramp_n(skin, 14), ramp_n(hair, 7)
    t[46], t[47] = t[45], (18, 10, 28)
    return t


FAIR = [(58, 24, 34), (150, 78, 60), (226, 152, 112), (255, 216, 176)]
TAN = [(50, 22, 28), (128, 66, 46), (196, 124, 80), (244, 190, 140)]
FIGHTERS = [
    colours([(38, 34, 66), (104, 104, 150), (188, 190, 216), (255, 252, 244)], [(60, 20, 0), (230, 140, 20), (255, 214, 90)], FAIR, [(14, 10, 16), (60, 40, 34), (120, 84, 56)]),
    colours([(40, 6, 30), (120, 18, 40), (206, 44, 44), (255, 128, 92)], [(10, 10, 14), (50, 50, 62), (120, 120, 140)], TAN, [(8, 8, 14), (30, 28, 40), (80, 76, 100)]),
    colours([(10, 12, 52), (24, 44, 120), (48, 100, 206), (140, 196, 255)], [(70, 60, 60), (200, 196, 190), (255, 255, 250)], FAIR, [(70, 30, 6), (190, 120, 30), (255, 220, 110)]),
]

# ── the belts ────────────────────────────────────────────────────────────────

BELT_PAL = 220                                          # in the sprites' palette: 4 a belt
BELTS = [                                               # white, yellow, orange, green, blue, brown, black
    [(70, 64, 76), (196, 190, 204), (255, 255, 252)], [(90, 50, 0), (240, 180, 20), (255, 236, 110)],
    [(90, 26, 0), (236, 104, 16), (255, 176, 84)], [(0, 40, 20), (20, 140, 60), (120, 226, 120)],
    [(8, 16, 70), (36, 84, 214), (130, 180, 255)], [(36, 16, 8), (116, 66, 34), (190, 130, 80)],
    [(8, 8, 12), (44, 42, 54), (112, 110, 130)],
]


def belt_picture():
    """A tied belt, 32 × 32 (its upper 20 lines): 0 nothing, 1 the line, 2–5 its shades from dark to light."""
    y, x = np.mgrid[0:32, 0:32].astype(float)
    a = np.zeros((32, 32), int)
    def part(inside, shade):
        nonlocal a
        a = np.where(outline(inside) & ~inside, 1, a)
        a = np.where(inside, 2 + np.clip(np.round(shade), 0, 3).astype(int), a)
    for side in (-1, 1):                                # the ends, hanging outwards
        mid = 15.5 + side * (1.5 + (y - 9) * 0.5)
        part((np.abs(x - mid) < 2.6) & (y >= 9) & (y < 18), 2.2 - (y - 9) * 0.14 - side * (x - mid) * 0.3)
    bend = 6.5 + 0.007 * (x - 15.5) ** 2                # round the waist
    part((np.abs(y - bend) < 2.6) & (x >= 1) & (x < 31), 2.4 - (y - bend) * 0.7 - np.abs(x - 15.5) * 0.06)
    part((np.abs(x - 15.5) < 3.6) & (np.abs(y - 7.5) < 3.6), 2.6 - (y - 7.5) * 0.4 - (x - 15.5) * 0.2)
    return a


# ── the letters ──────────────────────────────────────────────────────────────

CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:!?+-'/<>%_"


def rom_font():
    """The ROM's 8 × 8 letters, by character."""
    src = open(os.path.join(ROOT, 'rom', 'font8x8.s'), encoding='utf-8').read()
    nums = []
    for line in src.splitlines():
        m = re.match(r'\s*dc\.b\s+(.*)', line)
        if m:
            nums += [int(q.strip()[1:], 16) if q.strip().startswith('$') else int(q.strip()) for q in m.group(1).split(';')[0].split(',')]
    return nums


def glyph(font, ch):
    k = ord(ch)
    return np.array([[(font[k * 8 + r] >> (7 - c)) & 1 for c in range(8)] for r in range(8)])




def outline(on, n=1):
    e = on.copy()
    for _ in range(n):
        q = e.copy()
        for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1)):
            q |= np.roll(e, s, ax)
        e = q
    return e


def small_letters(font):
    """18 × 18: twice the ROM's, 1 its line, 2–9 its light from the top."""
    out = []
    for ch in CHARS:
        g = np.kron(glyph(font, ch), np.ones((2, 2), int)).astype(bool)
        a = np.zeros((18, 18), bool)
        a[1:17, 1:17] = g
        e = outline(a)
        shade = 2 + np.clip(np.arange(18) // 2 - 1, 0, 7)
        out.append(np.where(a, shade[:, None], np.where(e, 1, 0)).astype(np.uint8))
    return np.stack(out)


def big_letters(font, text):
    """The title's: 56 × 56, rounded, with an edge of light."""
    out = []
    for ch in text:
        g = glyph(font, ch).astype(float)
        k = 6
        a = np.zeros((56, 56))
        a[4:52, 4:52] = np.kron(g, np.ones((k, k)))
        ker = np.exp(-(np.arange(-8, 9) / 3.0) ** 2)
        ker /= ker.sum()
        b = np.apply_along_axis(lambda q: np.convolve(q, ker, 'same'), 0, a)
        b = np.apply_along_axis(lambda q: np.convolve(q, ker, 'same'), 1, b)
        on = b > 0.47
        gy, gx = np.gradient(b)
        lit = np.clip(0.62 - (np.arange(56)[:, None] - 4) / 78.0 - (gx + gy) * 2.6 * -1 * (b < 0.9), 0, 1)
        lv = 64 + np.clip(np.round(lit * 15), 0, 15).astype(int)
        out.append(np.where(on, lv, np.where(outline(on, 2), 1, 0)).astype(np.uint8))
    return np.stack(out)


# ── the bonus rounds ─────────────────────────────────────────────────────────

MOON_PAL, FIRE_PAL, SPARK_PAL = 112, 184, 200           # in the sprites' palette: 14 + 10 a moon, 16, 5 × 4
MOON_LIGHT = [[(18, 70, 92), (70, 168, 176), (176, 244, 230), (244, 255, 250)],
              [(120, 58, 40), (226, 140, 62), (255, 214, 130), (255, 250, 224)],
              [(110, 26, 74), (206, 74, 118), (255, 160, 176), (255, 236, 232)]]
SPARKS = [(120, 240, 224), (255, 196, 84), (255, 120, 150), (130, 170, 255), (200, 130, 255)]


def bonus_pictures():
    """The sprites (index 0: nothing) and their colours, $AARRGGBB."""
    y, x = np.mgrid[0:40, 0:40]
    dx, dy = x - 19.5, y - 19.5
    d = np.hypot(dx, dy)
    pal, moons = np.zeros((108, 4)), []
    for k, light in enumerate(MOON_LIGHT):
        at = MOON_PAL + 24 * k
        rad = 11.6
        nx, ny = dx / rad, dy / rad
        nz = np.sqrt(np.maximum(1 - nx * nx - ny * ny, 0))
        lit = np.clip(0.34 + 0.34 * nz - 0.30 * nx - 0.36 * ny, 0, 1)
        rr = np.random.default_rng(40 + k)
        for _ in range(6):
            t, q, cr = rr.uniform(0, 6.28), rr.uniform(0.1, 0.8), rr.uniform(1.6, 3.4)
            e = np.hypot(dx - np.cos(t) * q * rad, dy - np.sin(t) * q * rad) / cr
            lit = lit - np.clip(1 - e, 0, 1) * 0.30 + np.exp(-((e - 1.15) / 0.2) ** 2) * 0.12
        body = at + np.clip(np.round(lit * 13), 0, 13).astype(int)
        glow = np.clip(np.floor(np.clip(1 - (d - rad) / (20 - rad), 0, 1) ** 1.5 * 10), 0, 9)
        moons.append(np.where(d < rad, body, np.where(d < 19.6, at + 14 + glow.astype(int), 0)))
        pal[24 * k:24 * k + 14, 1:] = ramp_n(light, 14)
        pal[24 * k:24 * k + 14, 0] = 255
        pal[24 * k + 14:24 * k + 24, 1:] = light[2]
        pal[24 * k + 14:24 * k + 24, 0] = np.linspace(6, 120, 10)
    # the firework: a paper tube with bands of gold, a pointed cap, its fuse out of the top
    f0 = FIRE_PAL - MOON_PAL
    pal[f0:f0 + 6, 1:] = ramp_n([(84, 10, 40), (190, 30, 52), (255, 110, 96)], 6)
    pal[f0 + 6:f0 + 11, 1:] = ramp_n([(140, 74, 20), (240, 170, 50), (255, 244, 180)], 5)
    pal[f0 + 11, 1:], pal[f0 + 12, 1:], pal[f0 + 13, 1:] = (28, 10, 34), (214, 190, 160), (120, 90, 84)
    pal[f0:f0 + 16, 0] = 255
    fires = []
    for n in range(4):
        a = np.zeros((40, 40), int)
        side = (x - 19.5) / 7.5
        round_ = np.clip(1 - np.abs(side + 0.35), 0, 1)
        tube = (np.abs(x - 19.5) < 7) & (y >= 18) & (y < 36)
        cap = (y >= 11) & (y < 18) & (np.abs(x - 19.5) < (y - 10) * 1.0 + 0.6)
        a = np.where(tube, FIRE_PAL + np.clip(np.round(round_ * 5), 0, 5).astype(int), a)
        gold = cap | (tube & (((y >= 20) & (y < 23)) | ((y >= 31) & (y < 34))))
        a = np.where(gold, FIRE_PAL + 6 + np.clip(np.round(round_ * 4), 0, 4).astype(int), a)
        a = np.where((a == 0) & outline(a > 0), FIRE_PAL + 11, a)
        for i in range((9, 6, 4, 1)[n]):                 # the fuse, a little to the side
            fx, fy = 19 + int(round(2.4 * np.sin(i * 0.5))), 10 - i
            a[fy, fx], a[fy, fx + 1] = FIRE_PAL + 12, FIRE_PAL + 13
        fires.append(a)
    y, x = np.mgrid[0:16, 0:16]
    d = np.hypot(x - 7.5, y - 7.5)
    s0, sparks = SPARK_PAL - MOON_PAL, []
    for k, c in enumerate(SPARKS):
        at = SPARK_PAL + 4 * k
        sparks.append(np.where(d < 1.9, at + 3, np.where(d < 3.4, at + 2, np.where(d < 5.4, at + 1, np.where(d < 7.6, at, 0)))))
        for i, (alpha, white) in enumerate(((34, 0), (96, 0), (190, 0.25), (255, 0.8))):
            pal[s0 + 4 * k + i] = (alpha,) + tuple(np.array(c) * (1 - white) + 255 * white)
    return moons, fires, sparks, pal


def mirrors(moons, fire, pal):
    """The small shadow, and those of the pictures that the deck shows, without their glow."""
    y, x = np.mgrid[0:8, 0:40]
    out = [np.where(np.hypot((x - 19.5) / 15, (y - 3.5) / 3.6) < 1, 0x0842, KEY)]
    for a in moons + [fire]:
        c = pal[np.maximum(a - MOON_PAL, 0)]
        out.append(np.where((a == 0) | (c[..., 0] < 255), KEY, rgb565(c[..., 1:]).astype(int)))
    return b''.join(q.astype('>u2').tobytes() for q in out)


# ── the moves ────────────────────────────────────────────────────────────────

ORDER = ['stand', 'walk', 'duck', 'jump', 'punch', 'low', 'kick', 'high', 'sweep', 'fly', 'split', 'back', 'flip', 'block', 'fall', 'fold', 'trip', 'bow', 'win']
HITS = {'punch': (('hn',), 1), 'low': (('hn',), 1), 'kick': (('an',), 1), 'high': (('an',), 2), 'sweep': (('an',), 1),
        'fly': (('an',), 2), 'split': (('an', 'af'), 2), 'back': (('an',), 2)}


AIR = {'jump': (48, 0), 'fly': (48, 560), 'split': (50, 0), 'flip': (46, -640)}         # how high, how fast


def picture(p):
    return draw(p, BOX)


def words(f, name, rows):
    f.write(f'{name}:\n')
    for r in rows:
        f.write('        dc.w    ' + ','.join(str(int(q)) for q in r) + '\n')


def main():
    os.makedirs(OUT, exist_ok=True)
    a, sea, posts = place()
    for i, q in enumerate(posts):
        np.where(np.isnan(q[..., 0]), KEY, rgb565(np.nan_to_num(q))).astype('>u2').tofile(os.path.join(OUT, f'post{i}.bin'))
    rgb565(dither(a)).tofile(os.path.join(OUT, 'back.bin'))
    rgb565(dither(sea)).tofile(os.path.join(OUT, 'sea.bin'))
    y, x = np.mgrid[0:14, 0:96]
    e = np.hypot((x - 47.5) / 47, (y - 6.5) / 6.6)
    np.where(e < 1, 0x0842, KEY).astype('>u2').tofile(os.path.join(OUT, 'shadow.bin'))
    font = rom_font()
    small, big = small_letters(font), big_letters(font, 'THREMONS')
    small.tofile(os.path.join(OUT, 'letters.bin'))
    big.tofile(os.path.join(OUT, 'title.bin'))
    y, x = np.mgrid[0:16, 0:16]
    e = np.hypot(x - 7.5, y - 7.5)
    marks = [np.where(e < 6.9, np.where(e < 5.4, 80, 81), 0)]
    for k in range(3):
        lv = 82 + 6 * k + np.clip(np.round(2.5 + 2.6 * ((7.5 - y) + (x - 7.5) * 0.7) / 7), 0, 5).astype(int)
        marks.append(np.where(e < 6.9, np.where(e < 5.9, lv, 1), 0))
    y, x = np.mgrid[0:32, 0:32]
    dx, dy = x - 15.5, y - 15.5
    d, an = np.hypot(dx, dy), np.arctan2(dy, dx)
    for k in range(4):
        reach = (9, 14, 16, 16)[k] * (0.45 + 0.55 * np.abs(np.cos(an * 4 + k * 0.3)) ** 3)
        hole = (-1, 2, 7, 11.5)[k]
        q = np.where((d < reach) & (d > hole), np.where(d < reach * 0.55 + hole * 0.3, 2, 100), 0)
        marks.append(q)
    open(os.path.join(OUT, 'marks.bin'), 'wb').write(b''.join(m.astype(np.uint8).tobytes() for m in marks))
    moons, fires, sparks, bonus_pal = bonus_pictures()
    open(os.path.join(OUT, 'bonus.bin'), 'wb').write(b''.join(m.astype(np.uint8).tobytes() for m in moons + fires + sparks))
    open(os.path.join(OUT, 'mirror.bin'), 'wb').write(mirrors(moons, fires[0], bonus_pal))
    belt = belt_picture()
    open(os.path.join(OUT, 'belts.bin'), 'wb').write(b''.join(np.where(belt == 0, 0, np.where(belt == 1, 1, BELT_PAL + 4 * k + belt - 2)).astype(np.uint8).tobytes() for k in range(len(BELTS))))
    # every picture once
    poses = [(m, i, p) for m in ORDER for i, (p, _) in enumerate(MOVES[m])]
    with Pool() as pool:
        ims = pool.map(picture, [p for _, _, p in poses])
    data, frames, known, which, at = [], [], {}, {}, 0
    for (m, i, p), im in zip(poses, ims):
        ys, xs = np.nonzero(im)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        x1 += (x1 - x0) & 1
        cut = im[y0:y1, x0:x1]
        s = skeleton(p)
        low = min(s['an'][1], s['af'][1], s['hip'][1])
        row = (x0 + BOX[0], BOX[3] - y0, round(s['hip'][0] * 0.5 + s['neck'][0] * 0.5), max(round(low - 4), 0), round(max(s['head'][1], s['neck'][1], s['hip'][1]) + 8))
        key = (cut.shape, cut.tobytes(), row)
        if key not in known:
            known[key] = len(frames)
            frames.append((at, cut.shape[1], cut.shape[0]) + row)
            data.append(cut.tobytes())
            at += cut.size
        which[m, i] = known[key]
    open(os.path.join(OUT, 'fighter.bin'), 'wb').write(b''.join(data))
    with open(os.path.join(OUT, 'assets.i'), 'w', encoding='utf-8') as f:
        f.write('; Three Moons: the tables of the pictures and the moves. Made by tools/assets/examples/asm/threemoons/make_assets.py\n\n')
        f.write(f'FIGHTER_SIZE    equ     {at}\nN_FRAMES        equ     {len(frames)}\n')
        for n, q in (('HORIZON', HORIZON), ('SHORE', SHORE), ('FLOOR_Y', FLOOR), ('SEA_PAD', SEA_PAD), ('KEY', KEY), ('N_CHARS', len(CHARS)), ('MOON_PAL', MOON_PAL), ('BONUS_COLOURS', 108), ('BELT_PAL', BELT_PAL),
                     ('BELT_PIXELS', sum(int(((np.frombuffer(d, np.uint8) >= 17) & (np.frombuffer(d, np.uint8) < 25)).sum()) for d in data))):
            f.write(f'{n:<15} equ     {q}\n')
        for i, m in enumerate(ORDER):
            f.write(f'{"M_" + m.upper():<15} equ     {i}\n')
        f.write('\n        data\n\n; each picture: where in fighter.bin (L), width, height, its left edge and its top from the feet,\n; the body\'s middle, its lowest and its highest point (W)\nframes_table:\n')
        for q in frames:
            f.write(f'        dc.l    {q[0]}\n        dc.w    {",".join(str(int(z)) for z in q[1:])}\n')
        f.write('\nmoves_table:\n')
        for m in ORDER:
            f.write(f'        dc.l    mv_{m}\n')
        f.write('\n; a move: picture, frames it stays, what it gives (0: does not hit), where it hits (x, y), and a second place (y 0: none)\n')
        for m in ORDER:
            rows = []
            sk = [skeleton(p) for p, _ in MOVES[m]]
            if m in HITS:
                limbs, pts = HITS[m]
                ext = [abs(s[limbs[0]][0]) for s in sk]
                far = max(ext)
            for i, (p, ticks) in enumerate(MOVES[m]):
                hit = [0, 0, 0, 0, 0]
                if m in HITS and ext[i] > far * 0.93:
                    q = [sk[i][l] for l in limbs]
                    hit = [pts, round(q[0][0]), round(q[0][1])] + ([round(q[1][0]), round(q[1][1])] if len(q) > 1 else [0, 0])
                rows.append([which[m, i], ticks] + hit)
            words(f, f'mv_{m}', rows)
            f.write('        dc.w    -1\n')
        f.write('\n; a move in the air: the frame it leaves the ground, how long, how high, its speed forwards (8.8)\nair_table:\n')
        for m in ORDER:
            row = (0, 0, 0, 0)
            if m in AIR:
                at_, start, end = 0, None, None
                for i, (p, ticks) in enumerate(MOVES[m]):
                    low = p['hip'][1] < 30
                    if start is None and not low:
                        start = at_
                    if start is not None and end is None and low:
                        end = at_
                    at_ += ticks
                row = (start, end - start) + AIR[m]
            f.write(f'        dc.w    {row[0]},{row[1]},{row[2]},{row[3]}\n')
        f.write('\n; the colours of the three, RGB565, by the picture\'s value\n')
        for i, t in enumerate(FIGHTERS):
            c = rgb565(t[None])[0]
            f.write(f'colours{i}:\n        dc.w    $F81F,' + ','.join(f'${int(q):04X}' for q in c[1:]) + '\n')
        f.write('\n; the sprites\' palette: 1 the line, 2–9 white, 10–17 gold, 18–25 red, 26–33 blue, 64–79 the title, 80–100 the marks\n        even\nletter_pal:\n')
        pal = np.zeros((112, 3))
        pal[1] = (22, 10, 34)
        for k, c in enumerate(([(255, 255, 255), (255, 244, 220), (214, 190, 214)], [(255, 246, 190), (255, 200, 90), (232, 130, 40)],
                               [(255, 190, 170), (246, 92, 84), (200, 40, 60)], [(210, 236, 255), (110, 170, 255), (60, 100, 220)])):
            pal[2 + 8 * k:10 + 8 * k] = ramp_n(c, 8)
        pal[80], pal[81], pal[100] = (46, 24, 60), (150, 110, 150), (255, 206, 96)
        for k, t in enumerate(FIGHTERS):
            pal[82 + 6 * k:88 + 6 * k] = t[[5, 7, 9, 11, 13, 16]]
        pal[64:80] = ramp_n([(120, 40, 92), (214, 82, 96), (255, 170, 96), (255, 232, 170), (255, 255, 244)], 16)
        f.write('        dc.l    ' + ','.join('$%08X' % (0xFF000000 | int(r) << 16 | int(g) << 8 | int(b)) for r, g, b in np.round(pal)) + '\n')
        f.write(f'; the bonus rounds\' part of it, from {MOON_PAL}: 24 a moon (14 its light, 10 its glow), 16 the firework, 4 a colour of spark\nbonus_pal:\n')
        q = np.round(bonus_pal).astype(int)
        for i in range(0, len(q), 12):
            f.write('        dc.l    ' + ','.join('$%02X%02X%02X%02X' % tuple(c) for c in q[i:i + 12]) + '\n')
        f.write('\n; the belts: the eight shades of each in a fighter\'s picture, RGB565 …\nbelt_colours:\n')
        for c in BELTS:
            f.write('        dc.w    ' + ','.join(f'${int(q):04X}' for q in rgb565(ramp_n(c, 8)[None])[0]) + '\n')
        f.write(f'; … and the four of each as a sprite, from {BELT_PAL} in the palette\nbelt_pal:\n')
        for c in BELTS:
            f.write('        dc.l    ' + ','.join('$FF%02X%02X%02X' % tuple(int(v) for v in np.round(q)) for q in ramp_n(c, 4)) + '\n')
        f.write('; a wave: 256 steps round, ±256\nsine:\n')
        for k in range(16):
            f.write('        dc.w    ' + ','.join(str(int(round(256 * np.sin((k * 16 + j) * np.pi / 128)))) for j in range(16)) + '\n')
        f.write('chars:  dc.b    "' + CHARS + '",0\n        even\n\n        text\n')
    print(len(poses), 'pictures,', len(frames), 'of them different,', at, 'bytes')
    if len(sys.argv) > 1:                                # a look at it all: a folder for PNGs
        np.save(os.path.join(sys.argv[1], 'back.npy'), a)
        np.save(os.path.join(sys.argv[1], 'big.npy'), big)
        np.save(os.path.join(sys.argv[1], 'small.npy'), small)


if __name__ == '__main__':
    main()
