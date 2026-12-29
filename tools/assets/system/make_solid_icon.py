#!/usr/bin/env python3
"""Draws Solid's icon, 32 x 32, a byte a pixel in NovaOS's palette (0 see-through), in the colours that
stay whatever the look (the colour cube: 76 + r*30 + g*5 + b, r and g 0-5, b 0-4):

    python3 tools/assets/system/make_solid_icon.py

writes HD/system/apps/solid_icon.bin: a cube seen from a corner, lit from the left, a ball before it."""
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")


def cube(r, g, b):
    return 76 + r * 30 + g * 5 + b


TOP, LEFT, RIGHT, EDGE = cube(5, 4, 2), cube(5, 2, 0), cube(3, 1, 0), cube(1, 0, 0)
BALL = [cube(0, 1, 2), cube(0, 2, 3), cube(1, 3, 4), cube(3, 4, 4), 255]


def inside(x, y, corners):
    return all((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0]) >= 0 for a, b in zip(corners, corners[1:] + corners[:1]))


def icon():
    p = [[0] * 32 for _ in range(32)]
    a, b, c, d, e, f, g = (16, 1.5), (29, 7.5), (16, 13.5), (3, 7.5), (29, 22), (16, 28.5), (3, 22)
    for y in range(32):
        for x in range(32):
            q = (x + 0.5, y + 0.5)
            if inside(*q, [a, b, c, d]):
                p[y][x] = TOP
            elif inside(*q, [d, c, f, g]):
                p[y][x] = LEFT
            elif inside(*q, [c, b, e, f]):
                p[y][x] = RIGHT
    shape = [row[:] for row in p]
    for y in range(32):                                 # its outline, and its three edges
        for x in range(32):
            around = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
            if shape[y][x] and any(not (0 <= i < 32 and 0 <= j < 32) or not shape[j][i] for i, j in around):
                p[y][x] = EDGE
            elif shape[y][x] == TOP and shape[min(y + 1, 31)][x] in (LEFT, RIGHT) or shape[y][x] == LEFT and x + 1 < 32 and shape[y][x + 1] == RIGHT:
                p[y][x] = 255
    cx, cy, r = 23, 23, 7.2                             # the ball
    for y in range(32):
        for x in range(32):
            dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / r
            if dx * dx + dy * dy <= 1:
                z = math.sqrt(1 - dx * dx - dy * dy)
                light = max(0, -0.5 * dx - 0.6 * dy + 0.62 * z)
                rim = dx * dx + dy * dy > 0.8
                p[y][x] = cube(0, 0, 1) if rim else BALL[min(4, int(light * 4.6))]
    return p


path = os.path.normpath(os.path.join(ROOT, "HD", "system", "apps", "solid_icon.bin"))
if __name__ == "__main__":
    import sys
    path = sys.argv[1] if len(sys.argv) > 1 else path
    with open(path, "wb") as f:
        f.write(bytes(v for row in icon() for v in row))
    print(path)
