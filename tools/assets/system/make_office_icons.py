#!/usr/bin/env python3
"""Draws the office apps' icons, 32 x 32, a byte a pixel in NovaOS's palette (0 see-through), in the
colours that stay whatever the look (the colour cube: 76 + r*30 + g*5 + b, r and g 0-5, b 0-4):

    python3 tools/assets/system/make_office_icons.py

writes HD/system/apps/write_icon.bin: a page of text, a pencil across it."""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")


def cube(r, g, b):
    return 76 + r * 30 + g * 5 + b


PAPER, EDGE, FOLD = 255, cube(3, 3, 3), cube(4, 4, 3)
INK, BLUE = cube(1, 1, 1), cube(0, 2, 4)
WOOD, LEAD, PAINT, PAINTDARK, RUBBER, BAND = cube(5, 4, 2), cube(1, 1, 1), cube(5, 4, 0), cube(4, 3, 0), cube(5, 2, 2), cube(3, 3, 3)


def write_icon():
    p = [[0] * 32 for _ in range(32)]
    # the page, its corner folded
    for y in range(2, 31):
        for x in range(5, 26):
            p[y][x] = PAPER
    for y in range(2, 31):
        p[y][5] = p[y][25] = EDGE
    for x in range(5, 26):
        p[2][x] = p[30][x] = EDGE
    for i in range(6):
        for j in range(6 - i):
            p[2 + i][25 - j] = 0
        p[2 + i][25 - (6 - i)] = EDGE
        p[7][19 + i] = EDGE
    for i in range(5):
        for j in range(i + 1):
            p[3 + i][20 + j] = FOLD
    # a heading in blue, then lines of text
    for x in range(8, 18):
        p[6][x] = p[7][x] = BLUE
    for y, end in ((11, 23), (14, 22), (17, 23), (20, 19), (23, 22), (26, 16)):
        for x in range(8, end):
            if (x * 7 + y) % 9 != 0:
                p[y][x] = INK
    # the pencil, from the lower left up to the right
    for t in range(0, 19):
        cx, cy = 12 + t, 28 - t
        for k in (-1, 0, 1):
            x, y = cx + k, cy + k
            if 0 <= x < 32 and 0 <= y < 32:
                if t < 2:
                    p[y][x] = LEAD if k == 0 else WOOD
                elif t < 5:
                    p[y][x] = WOOD
                elif t < 15:
                    p[y][x] = PAINTDARK if k == 1 else PAINT
                elif t < 16:
                    p[y][x] = BAND
                else:
                    p[y][x] = RUBBER
    p[29][11] = LEAD
    return p


def save(name, p):
    path = os.path.normpath(os.path.join(ROOT, "HD", "system", "apps", name))
    with open(path, "wb") as f:
        f.write(bytes(v for row in p for v in row))
    print(path)


save("write_icon.bin", write_icon())
