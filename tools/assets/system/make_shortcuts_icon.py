#!/usr/bin/env python3
"""Draws Keyboard Shortcuts' icon, 32 x 32, a byte a pixel in NovaOS's palette (0 see-through), in the colours that
stay whatever the look (the colour cube: 76 + r*30 + g*5 + b, r and g 0-5, b 0-4):

    python3 tools/assets/system/make_shortcuts_icon.py

writes HD/system/apps/shortcuts_icon.bin: a keyboard seen from above, one of its keys lit."""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")


def cube(r, g, b):
    return 76 + r * 30 + g * 5 + b


EDGE, CASE, RIM = cube(1, 1, 1), cube(4, 4, 3), cube(5, 5, 4)
KEY, SIDE, LIT, LITSIDE = 255, cube(2, 2, 2), cube(5, 4, 1), cube(3, 2, 0)


def icon():
    p = [[0] * 32 for _ in range(32)]
    for y in range(6, 27):                              # the case, its corners rounded, light along its top
        for x in range(1, 31):
            corner = min(x - 1, 30 - x) + min(y - 6, 26 - y)
            if corner < 2:
                continue
            side = x in (1, 30) or y in (6, 26) or corner == 2
            p[y][x] = EDGE if side else RIM if y == 7 else CASE

    def key(x, y, w, face=KEY, under=SIDE):             # a key: its face, and its side under it
        for a in range(w):
            for b in range(3):
                p[y + b][x + a] = face
            p[y + 3][x + a] = under

    for row, start in ((9, 4), (14, 4)):
        for n in range(6):
            key(start + n * 4, row, 3)
    key(4, 19, 3)
    key(8, 19, 3, LIT, LITSIDE)                         # the one that is lit, beside the space bar
    key(12, 19, 11)
    key(24, 19, 3)
    return bytes(v for row in p for v in row)


if __name__ == "__main__":
    path = os.path.join(ROOT, "HD", "system", "apps", "shortcuts_icon.bin")
    open(path, "wb").write(icon())
    print("wrote", os.path.normpath(path))
