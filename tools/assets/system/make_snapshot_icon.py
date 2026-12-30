#!/usr/bin/env python3
"""Draws Snapshot's icon, 32 x 32, a byte a pixel in NovaOS's palette (0 see-through), in the colours that
stay whatever the look (the colour cube: 76 + r*30 + g*5 + b, r and g 0-5, b 0-4):

    python3 tools/assets/system/make_snapshot_icon.py

writes HD/system/apps/snapshot_icon.bin: a camera, its lens a small screen's blue, in the corners of the
frame that chooses a part of the screen."""
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")


def cube(r, g, b):
    return 76 + r * 30 + g * 5 + b


FRAME = cube(1, 3, 4)
EDGE, BODY, LIGHT, BAND = cube(1, 1, 1), cube(3, 3, 2), cube(4, 4, 3), cube(1, 1, 2)
RING, GLASS, DEEP, SHINE, FLASH = cube(5, 5, 4), cube(1, 3, 4), cube(0, 1, 2), 255, cube(5, 4, 1)


def icon():
    p = [[0] * 32 for _ in range(32)]
    for a in range(7):                                  # the frame's corners, two pixels thick
        for b in range(2):
            for x, y in ((a, b), (b, a)):
                for px, py in ((x, y), (31 - x, y), (x, 31 - y), (31 - x, 31 - y)):
                    p[py][px] = FRAME

    def box(x0, y0, x1, y1, ink, edge):                 # a box, its corners rounded
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if min(x - x0, x1 - x) + min(y - y0, y1 - y) < 1:
                    continue
                side = x in (x0, x1) or y in (y0, y1) or min(x - x0, x1 - x) + min(y - y0, y1 - y) == 1
                p[y][x] = edge if side else ink

    box(11, 6, 20, 12, LIGHT, EDGE)                     # the finder on top of it, the body
    box(4, 9, 27, 25, BODY, EDGE)
    for x in range(6, 26):
        p[10][x] = LIGHT
    for y in range(13, 21):                             # a darker band across it
        for x in range(5, 27):
            p[y][x] = BAND
    for y in (11, 12):                                  # the flash
        for x in (22, 23, 24):
            p[y][x] = FLASH
    for y in range(8, 27):                              # the lens
        for x in range(6, 27):
            d = math.hypot(x - 15.5, y - 17)
            if d <= 7.2:
                p[y][x] = EDGE
            if d <= 6.3:
                p[y][x] = RING
            if d <= 4.8:
                p[y][x] = GLASS if y > 17 or d > 3.4 else DEEP
            if d <= 2.4:
                p[y][x] = DEEP
    p[14][13] = p[14][14] = p[15][13] = SHINE
    return bytes(v for row in p for v in row)


if __name__ == "__main__":
    path = os.path.join(ROOT, "HD", "system", "apps", "snapshot_icon.bin")
    with open(path, "wb") as f:
        f.write(icon())
    print("wrote", os.path.normpath(path))
