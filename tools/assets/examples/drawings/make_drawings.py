#!/usr/bin/env python3
"""Makes the example drawings for Draft (HD/examples/drawings/*.n68d; the format is in the manual's chapter on
the assembler, "An .n68d file"):

    python3 tools/assets/examples/drawings/make_drawings.py"""
import math
import os
import struct
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..")
LINE, RECT, CIRCLE, ARC, MEASURE = 1, 2, 3, 4, 5
THICK, THIN, DASHED, CENTRE = 0, 1, 2, 3
A4, A4_UP, A3, A3_UP = 0, 1, 2, 3


class Drawing:
    def __init__(self, sheet, scale, grid):
        self.sheet, self.scale, self.grid, self.items = sheet, scale, grid, []

    def add(self, kind, style, *mm):
        v = [round(x * 100) for x in mm] + [0] * (6 - len(mm))
        self.items.append(struct.pack(">BBH6i4x", kind, style, 0, *v))

    def line(self, x1, y1, x2, y2, style=THICK):
        self.add(LINE, style, x1, y1, x2, y2)

    def rect(self, x, y, w, h, style=THICK):
        self.add(RECT, style, x, y, x + w, y + h)

    def circle(self, x, y, r, style=THICK):
        self.add(CIRCLE, style, x, y, r)

    def arc(self, x, y, r, a0, a1, style=THICK):
        """From the angle a0 against the clock to a1, in degrees."""
        p = [(x + r * math.cos(math.radians(a)), y + r * math.sin(math.radians(a))) for a in (a0, a1, (a0 + a1) / 2)]
        self.add(ARC, style, *p[0], *p[1], *p[2])

    def measure(self, x1, y1, x2, y2, x3, y3):
        self.add(MEASURE, THIN, x1, y1, x2, y2, x3, y3)

    def save(self, path):
        with open(path, "wb") as f:
            f.write(struct.pack(">4sHHHHii12x", b"N68D", 1, self.sheet, self.scale, 0, round(self.grid * 100), len(self.items)))
            f.write(b"".join(self.items))


def shelf():
    """A bookshelf, from the front and from the side, 1:10."""
    d = Drawing(A4, 10, 50)
    x, y, w, h, t = 500, 380, 900, 1400, 20
    d.rect(x, y, t, h)                                              # the sides, the top, the shelves
    d.rect(x + w - t, y, t, h)
    for up in (60, 390, 720, 1050, h - t):
        d.rect(x + t, y + up, w - 2 * t, t)
    d.rect(x + t, y, w - 2 * t, 60)                                 # its plinth
    d.line(x + t, y + 60 + t, x + w - t, y + 390, DASHED)           # the back's cross, behind
    d.line(x + t, y + 390, x + w - t, y + 60 + t, DASHED)
    d.measure(x, y + h, x + w, y + h, x + w / 2, y + h + 110)
    d.measure(x, y, x, y + h, x - 230, y + h / 2)
    for a, b in ((60 + t, 390), (390 + t, 720), (720 + t, 1050)):
        d.measure(x, y + a, x, y + b, x - 110, y + a + 100)
    s = 1900                                                        # from the side
    d.rect(s, y, 300, h)
    d.rect(s + 290, y + 60, 10, h - 60, THIN)
    for up in (60, 390, 720, 1050, h - t):
        d.line(s, y + up, s + 290, y + up, DASHED)
        d.line(s, y + up + t, s + 290, y + up + t, DASHED)
    d.measure(s, y + h, s + 300, y + h, s + 150, y + h + 110)
    return d


def bracket():
    """A bracket with three holes, 1:1."""
    d = Drawing(A4, 1, 5)
    x, y = 125, 95
    d.arc(x, y, 35, 90, 270)                                        # its large end, and the arm's small one
    d.line(x, y + 35, x + 40, y + 35)
    d.line(x, y - 35, x + 40, y - 35)
    d.arc(x + 40, y + 25, 10, 0, 90)
    d.arc(x + 40, y - 25, 10, -90, 0)
    d.line(x + 50, y + 25, x + 50, y + 15)
    d.line(x + 50, y - 25, x + 50, y - 15)
    d.line(x + 50, y + 15, x + 95, y + 15)
    d.line(x + 50, y - 15, x + 95, y - 15)
    d.arc(x + 95, y, 15, -90, 90)
    d.circle(x, y, 20)
    d.circle(x, y, 27.5, CENTRE)
    for a in (120, 240):
        d.circle(x + 27.5 * math.cos(math.radians(a)), y + 27.5 * math.sin(math.radians(a)), 3)
    d.circle(x + 95, y, 7)
    d.line(x - 45, y, x + 120, y, CENTRE)                           # its middle lines
    d.line(x, y - 45, x, y + 45, CENTRE)
    d.line(x + 95, y - 22, x + 95, y + 22, CENTRE)
    d.measure(x, y - 35, x + 95, y - 7, x + 45, y - 60)
    d.measure(x - 35, y, x + 110, y, x + 45, y - 72)
    d.measure(x, y - 35, x, y + 35, x - 60, y)
    d.measure(x + 95, y - 15, x + 95, y + 15, x + 130, y)
    d.measure(x - 20, y, x + 20, y, x, y + 52)
    d.measure(x + 88, y, x + 102, y, x + 95, y + 40)
    return d


def main(folder):
    os.makedirs(folder, exist_ok=True)
    shelf().save(os.path.join(folder, "shelf.n68d"))
    bracket().save(os.path.join(folder, "bracket.n68d"))


main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "HD", "examples", "drawings"))
