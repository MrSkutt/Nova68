#!/usr/bin/env python3
"""Draws Curves' icon, 32 x 32, a byte a pixel in NovaOS's palette (0 see-through), in the colours that
stay whatever the look (the colour cube: 76 + r*30 + g*5 + b, r and g 0-5, b 0-4):

    python3 tools/assets/system/make_curves_icon.py

writes HD/system/apps/curves_icon.bin: a dark diagram with its lines, a sine in blue and a cosine in
orange (X and Y, as the app draws them), and the ball that goes by them."""
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")


def cube(r, g, b):
    return 76 + r * 30 + g * 5 + b


BACK, LINE, EDGE = cube(0, 0, 1), cube(1, 1, 2), cube(2, 2, 3)
BLUE, BLUE_DIM = cube(1, 4, 4), cube(0, 2, 3)
ORANGE, ORANGE_DIM = cube(5, 3, 0), cube(3, 1, 0)
BALL, SHINE, RIM = cube(5, 5, 3), 255, cube(4, 3, 0)


def icon():
    p = [[0] * 32 for _ in range(32)]
    x0, y0, x1, y1 = 2, 4, 29, 27                       # the diagram, its corners rounded
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            near = min(x - x0, x1 - x) + min(y - y0, y1 - y)
            if near < 2:
                continue
            side = x in (x0, x1) or y in (y0, y1) or near == 2 and min(x - x0, x1 - x, y - y0, y1 - y) == 1
            p[y][x] = EDGE if side else BACK
    for x in range(x0 + 1, x1):                         # its lines
        if p[15][x] == BACK or p[15][x] == LINE:
            p[15][x] = LINE
    for y in range(y0 + 1, y1):
        for x in (9, 16, 23):
            if p[y][x] == BACK:
                p[y][x] = LINE

    def curve(ink, dim, begins):                        # a wave across it, two pixels thick
        last = None
        for x in range(x0 + 1, x1):
            y = 15.5 - 8.2 * math.sin(2 * math.pi * ((x - x0 - 1) / (x1 - x0 - 1) + begins))
            at = int(round(y))
            top, bottom = (at, at) if last is None else (min(at, last), max(at, last))
            for yy in range(top, bottom + 1):
                p[yy][x] = ink
            if p[bottom + 1][x] in (BACK, LINE):
                p[bottom + 1][x] = dim
            last = at

    curve(ORANGE, ORANGE_DIM, 0.25)
    curve(BLUE, BLUE_DIM, 0)
    cx, cy = 12.5, 8.5                                  # the ball, where the two meet
    for y in range(3, 15):
        for x in range(7, 19):
            d = math.hypot(x - cx, y - cy)
            if d <= 3.6:
                p[y][x] = RIM if d > 2.9 else BALL
    p[7][11] = p[7][12] = p[8][11] = SHINE
    return p


path = os.path.normpath(os.path.join(ROOT, "HD", "system", "apps", "curves_icon.bin"))
with open(path, "wb") as f:
    f.write(bytes(v for row in icon() for v in row))
print(path)
