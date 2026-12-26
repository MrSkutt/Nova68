#!/usr/bin/env python3
"""Draws the office apps' icons, 32 x 32, a byte a pixel in NovaOS's palette (0 see-through), in the
colours that stay whatever the look (the colour cube: 76 + r*30 + g*5 + b, r and g 0-5, b 0-4):

    python3 tools/assets/system/make_office_icons.py

writes HD/system/apps/write_icon.bin (a page of text, a pencil across it), calc_icon.bin (a sheet of
cells, a bar chart over it), cards_icon.bin (index cards in a box) and folio_icon.bin (a laid-out
page: a heading, a picture, two columns)."""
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


def calc_icon():
    p = [[0] * 32 for _ in range(32)]
    head, grid, green, greendark = cube(4, 4, 4), cube(3, 3, 3), cube(1, 4, 1), cube(0, 3, 0)
    for y in range(4, 29):                      # the sheet
        for x in range(3, 29):
            p[y][x] = PAPER
    for x in range(3, 29):                      # its head row, its first column
        for y in range(4, 9):
            p[y][x] = head
    for y in range(4, 29):
        for x in range(3, 8):
            p[y][x] = head
    for y in range(4, 29):                      # its lines
        for x in (3, 8, 15, 22, 28):
            p[y][x] = grid
    for x in range(3, 29):
        for y in (4, 9, 14, 19, 24, 28):
            p[y][x] = grid
    for x0, y0 in ((9, 11), (16, 11), (23, 11), (9, 16), (16, 16), (9, 21)):    # numbers in cells
        for k in range(4):
            if (x0 + k) % 3 != 2:
                p[y0][x0 + 1 + k] = INK
    for x0, h in ((17, 6), (21, 10), (25, 4)):  # the bars, over the lower right
        for y in range(27 - h, 27):
            for x in range(x0, x0 + 3):
                p[y][x] = green if x < x0 + 2 else greendark
    return p


def cards_icon():
    p = [[0] * 32 for _ in range(32)]
    red, blue, box, boxdark, tab = cube(5, 1, 1), cube(3, 4, 4), cube(3, 2, 1), cube(2, 1, 0), cube(4, 4, 2)
    for i, (x0, y0) in enumerate(((9, 3), (6, 7), (3, 11))):   # three cards, one before the other
        for y in range(y0, y0 + 13):
            for x in range(x0, x0 + 22):
                p[y][x] = PAPER
        for x in range(x0, x0 + 22):                            # their edges
            p[y0][x] = INK
            p[y0 + 12][x] = INK
        for y in range(y0, y0 + 13):
            p[y][x0] = INK
            p[y][x0 + 21] = INK
        for x in range(x0 + 1, x0 + 21):                        # a red line under the name
            p[y0 + 3][x] = red
        for x in range(x0 + 14, x0 + 20):                       # a tab
            p[y0 - 1][x] = tab if i == 2 else INK
    for x in range(x0 + 3, x0 + 12):                            # the front one: its name and lines
        p[y0 + 2][x] = INK
    for k in (6, 9):
        for x in range(x0 + 1, x0 + 21):
            p[y0 + k][x] = blue
    for y in range(20, 30):                                     # the box they stand in
        for x in range(1, 31):
            p[y][x] = box if y > 21 else boxdark
    for x in range(1, 31):
        p[29][x] = boxdark
    return p


def folio_icon():
    p = [[0] * 32 for _ in range(32)]
    # a page, upright, its shadow
    for y in range(3, 31):
        for x in range(7, 27):
            p[y][x] = PAPER
    for y in range(4, 32):
        if y < 32:
            p[y][27] = cube(2, 2, 2)
    for x in range(8, 28):
        p[31][x] = cube(2, 2, 2)
    for y in range(3, 31):
        p[y][7] = p[y][26] = EDGE
    for x in range(7, 27):
        p[3][x] = p[30][x] = EDGE
    # a heading across it
    for x in range(10, 24):
        p[6][x] = p[7][x] = INK
    # a picture: a sun over hills, in a frame
    for y in range(10, 18):
        for x in range(10, 24):
            p[y][x] = cube(3, 4, 4)
    for x in range(10, 24):
        p[10][x] = p[17][x] = BLUE
    for y in range(10, 18):
        p[y][10] = p[y][23] = BLUE
    for y in range(11, 17):
        for x in range(11, 23):
            hill = 15 - abs(x - 15) // 2 if x < 19 else 14 + abs(x - 20) // 2
            if y >= hill:
                p[y][x] = cube(1, 3, 1)
    for y, x in ((12, 19), (12, 20), (13, 19), (13, 20)):
        p[y][x] = cube(5, 4, 0)
    # two columns of text
    for y in (20, 22, 24, 26, 28):
        for x in range(10, 16):
            p[y][x] = INK
        for x in range(18, 24):
            if not (y == 28 and x > 21):
                p[y][x] = INK
    return p


def show_icon():
    p = [[0] * 32 for _ in range(32)]
    # a screen on its stand: a slide on it
    for y in range(4, 23):
        for x in range(2, 30):
            p[y][x] = PAPER
    for x in range(2, 30):
        p[4][x] = p[22][x] = EDGE
    for y in range(4, 23):
        p[y][2] = p[y][29] = EDGE
    for x in range(1, 31):
        p[2][x] = p[3][x] = INK
    # its title, a line under it
    for x in range(5, 19):
        p[7][x] = p[8][x] = INK
    for x in range(5, 27):
        p[10][x] = BLUE
    # three points
    for y, w in ((13, 12), (16, 9), (19, 11)):
        p[y][5] = p[y][6] = cube(5, 2, 0)
        for x in range(8, 8 + w):
            p[y][x] = cube(2, 2, 2)
    # a chart beside them
    for x, h in ((22, 3), (24, 5), (26, 7)):
        for y in range(20 - h, 20):
            p[y][x] = p[y][x + 1] = BLUE
    # the stand
    for y in range(23, 27):
        p[y][15] = p[y][16] = INK
    for i in range(4):
        p[27 + i][14 - i] = p[27 + i][17 + i] = INK
    return p


def base_icon():
    p = [[0] * 32 for _ in range(32)]
    # a drum of three discs, a table before it
    def disc(top, body, edge):
        for y in range(top, top + 7):
            for x in range(4, 22):
                r = 0 if 6 <= x < 20 else (1 if 5 <= x < 21 else 2)
                if top + r <= y < top + 7 - r:
                    p[y][x] = body
        for x in range(6, 20):
            p[top][x] = edge
            p[top + 6][x] = INK
        for x in range(5, 21):
            p[top + 1][x] = edge
        for y in range(top + 2, top + 5):
            p[y][4] = p[y][21] = INK
    disc(17, cube(0, 2, 4), cube(2, 4, 4))
    disc(10, cube(0, 2, 4), cube(2, 4, 4))
    disc(3, cube(0, 2, 4), cube(3, 5, 4))
    for y in range(15, 30):
        for x in range(14, 30):
            p[y][x] = PAPER
    for x in range(14, 30):
        p[15][x] = p[29][x] = EDGE
        p[16][x] = p[17][x] = cube(5, 3, 0)
    for y in range(15, 30):
        p[y][14] = p[y][29] = EDGE
    for y in (21, 25):
        for x in range(15, 29):
            p[y][x] = cube(3, 3, 3)
    for y in range(18, 29):
        p[y][20] = p[y][25] = cube(3, 3, 3)
    return p


save("write_icon.bin", write_icon())
save("calc_icon.bin", calc_icon())
save("cards_icon.bin", cards_icon())
save("folio_icon.bin", folio_icon())
save("show_icon.bin", show_icon())
save("base_icon.bin", base_icon())
