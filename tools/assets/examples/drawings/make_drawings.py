#!/usr/bin/env python3
"""Makes the example drawings for Draft (HD/examples/drawings/*.n68d; the format is in the manual's chapter on
the assembler, "An .n68d file"):

    python3 tools/assets/examples/drawings/make_drawings.py

They have no pictures in them yet, which Folio, Show and Write take them by: pictures.txt has Draft put them there."""
import math
import os
import struct
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..")
LINE, RECT, CIRCLE, ARC, MEASURE, TEXT, ARROW = 1, 2, 3, 4, 5, 6, 9
THICK, THIN, DASHED, CENTRE, MIDDLE = 0, 1, 2, 3, 4                 # (MIDDLE: a text round its place)
RIGHT, UP, LEFT, DOWN = 0, 1, 2, 3
A4, A4_UP, A3, A3_UP = 0, 1, 2, 3
RISING, FALLING, CROSSED, CLOSE = 1, 2, 3, 4
SANS, SERIF, BOLD, ITALIC = 0, 1, 1, 2


class Drawing:
    def __init__(self, sheet, scale, grid):
        self.sheet, self.scale, self.grid, self.items = sheet, scale, grid, []
        self.layers = ["Drawing", "Red", "Blue", "Green", "Orange", "Violet", "Turquoise", "Grey"]
        self.layer, self.group, self.pattern, self.groups, self.letters = 0, 0, 0, 0, b""
        self.one, self.ones = 0, 0

    def add(self, kind, style, *mm):
        v = [round(x * 100) for x in mm] + [0] * (6 - len(mm))
        self.put(kind, style, v)

    def put(self, kind, style, v):
        self.items.append((kind, style, 0, *v, self.layer, self.group, self.pattern, self.one))

    def hatched(self, pattern):
        """What is drawn from here on is the edge of one part with that hatching; 0: of none."""
        self.groups += 1 if pattern else 0
        self.group, self.pattern = self.groups if pattern else 0, pattern

    def together(self, more=True):
        """What is drawn from here on is chosen as one thing; False: each for itself."""
        self.ones += 1 if more else 0
        self.one = self.ones if more else 0

    def arrow(self, x1, y1, way1, x2, y2, way2):
        """From a box's edge to another's, the ways out of them."""
        self.put(ARROW, THICK, [round(v * 100) for v in (x1, y1, x2, y2)] + [0, (way1 | 4) | (way2 | 4) << 3])

    def text(self, x, y, size, letters, angle=0, font=SANS, look=0, style=0):
        """Letters of so many points on paper, from x, y on (or round it: MIDDLE)."""
        self.put(TEXT, style, [round(x * 100), round(y * 100), round(size * 10), round(angle * 100), len(self.letters), look << 16 | font])
        self.letters += letters.encode("utf-8") + b"\0"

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

    def save(self, path, version=1, sign=0, held=(0, 0)):
        """A part of the box is held somewhere, in hundredths of a millimetre, and is a sign or not."""
        tail = b""
        if version >= 2:                                            # the layers, the fonts and the letters
            tail = b"".join(struct.pack(">H18s", 0, n.encode("utf-8")) for n in self.layers)
            tail += struct.pack(">HH24s24s", 0, 2, b"sans", b"serif") + self.letters
        with open(path, "wb") as f:
            f.write(struct.pack(">4sHHHHiiiii", b"N68D", version, self.sheet, self.scale, sign, round(self.grid * 100), len(self.items), len(tail), *held))
            f.write(b"".join(struct.pack(">BBH6iBBBB", *i) for i in self.items) + tail)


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


def cabin():
    """A cabin from above, 1:50, on layers: its walls hatched, its rooms named."""
    d = Drawing(A4, 50, 100)
    walls, doors, sizes, garden, things, boards, glass, names = range(8)
    d.layers = ["Walls", "Doors", "Measures", "Garden", "Furniture", "Terrace", "Windows", "Names"]
    x, y, w, h, t = 2900, 3300, 7600, 5400, 200

    d.layer = walls
    for a, b, c, e in ((0, 0, 1500, t), (2400, 0, 2200, t), (6100, 0, w - 6100, t),                     # the front
                       (0, h - t, 1000, t), (2200, h - t, 2600, t), (6000, h - t, w - 6000, t),         # the back
                       (0, t, t, 2200), (0, 3600, t, h - t - 3600),                                     # the sides
                       (w - t, t, t, 800), (w - t, 2400, t, h - t - 2400),
                       (4400, t, 100, 1600), (4400, 2600, 100, 800), (4400, 4100, 100, h - t - 4100),   # inside
                       (4500, 3000, w - t - 4500, 100)):
        d.hatched(CLOSE)
        d.rect(x + a, y + b, c, e)
    d.hatched(0)

    d.layer = glass
    for a, b, c, e in ((4600, 50, 1500, 100), (1000, h - 150, 1200, 100), (4800, h - 150, 1200, 100),
                       (50, 2400, 100, 1200), (w - 150, 1000, 100, 1400)):
        d.rect(x + a, y + b, c, e, THIN)
        if c > e:
            d.line(x + a, y + b + 50, x + a + c, y + b + 50, THIN)
        else:
            d.line(x + a + 50, y + b, x + a + 50, y + b + e, THIN)

    d.layer = doors                                                 # each: its hinge, how wide, from and to
    for a, b, r, a0, a1 in ((1500, t, 900, 0, 90), (4500, 1800, 800, 0, 90), (4500, 4100, 700, -90, 0)):
        d.arc(x + a, y + b, r, a0, a1, THIN)
        end = math.radians(a1)
        d.line(x + a, y + b, x + a + r * math.cos(end), y + b + r * math.sin(end))

    d.layer = things
    d.rect(x + 5400, y + 400, 1950, 1500)                           # the bed
    d.rect(x + 6850, y + 500, 400, 600, THIN)
    d.rect(x + 6850, y + 1200, 400, 600, THIN)
    d.circle(x + 2200, y + 3300, 600)                               # the table and its chairs
    for a in range(45, 360, 90):
        d.circle(x + 2200 + 850 * math.cos(math.radians(a)), y + 3300 + 850 * math.sin(math.radians(a)), 200, THIN)
    d.rect(x + 3500, y + 500, 800, 1800)                            # the sofa
    d.rect(x + 4050, y + 500, 250, 1800, THIN)
    d.hatched(CROSSED)                                              # the stove
    d.rect(x + 300, y + 4400, 700, 700)
    d.hatched(0)
    d.rect(x + 6500, y + 4300, 800, 800)                            # the shower, the basin
    d.line(x + 6500, y + 4300, x + 7300, y + 5100, THIN)
    d.line(x + 6500, y + 5100, x + 7300, y + 4300, THIN)
    d.rect(x + 5300, y + 3150, 700, 450)
    d.circle(x + 5650, y + 3380, 150, THIN)

    d.layer = boards
    d.hatched(FALLING)
    d.rect(x + 300, y - 1500, 4000, 1500)
    d.hatched(0)

    d.layer = garden
    for a, b, r in ((-1300, 4300, 750), (-1500, 1200, 500), (9400, 4400, 800), (9500, 1000, 600)):
        d.circle(x + a, y + b, r)
        d.circle(x + a, y + b, r * 0.6, DASHED)
        d.circle(x + a, y + b, 60, THIN)

    d.layer = sizes
    d.measure(x, y + h, x + w, y + h, x + w / 2, y + h + 900)
    d.measure(x, y + h, x + 4400, y + h, x + 2200, y + h + 450)
    d.measure(x + 4500, y + h, x + w, y + h, x + 6000, y + h + 450)
    d.measure(x + w, y, x + w, y + h, x + w + 500, y + h / 2)

    d.layer = names
    d.text(x + 900, y + 2050, 14, "Living Room")
    d.text(x + 1500, y + 1700, 9, "21 m²", look=ITALIC)
    d.text(x + 5400, y + 2350, 14, "Bedroom")
    d.text(x + 4950, y + 4350, 14, "Bath")
    d.text(x + 1650, y - 1850, 12, "Terrace")
    d.text(x - 300, y + 2550, 10, "To the lake", 90, SERIF, ITALIC)
    d.layer = walls
    d.text(700, 700, 20, "A Cabin by the Lake", font=SERIF, look=BOLD)
    return d


def flowchart():
    """How a game is made, as boxes and arrows: move a box, and its arrows come along."""
    d = Drawing(A4, 1, 5)
    words, blue, green, orange, grey = 0, 2, 3, 4, 7
    d.layers = ["Words", "Red", "Steps", "Start and End", "Question", "Violet", "Turquoise", "Arrows"]
    w, h, r = 50, 20, 8

    def inside(x, y, letters):
        d.layer = words
        d.text(x, y, 14, letters, style=MIDDLE)

    def step(x, y, letters):
        d.layer = blue
        d.rect(x - w / 2, y - h / 2, w, h)
        inside(x, y, letters)

    def end(x, y, letters):                                         # (with round corners: lines and arcs, together)
        d.layer = green
        d.together()
        a, b = w / 2 - r, h / 2 - r
        for s in (1, -1):
            d.line(x - a, y + s * h / 2, x + a, y + s * h / 2)
            d.line(x + s * w / 2, y - b, x + s * w / 2, y + b)
        for n, (i, j) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            d.arc(x + i * a, y + j * b, r, n * 90, n * 90 + 90)
        d.together(False)
        inside(x, y, letters)

    def question(x, y, letters):
        d.layer = orange
        d.together()
        p = ((x - 30, y), (x, y + 20), (x + 30, y), (x, y - 20))
        for n in range(4):
            d.line(*p[n], *p[(n + 1) % 4])
        d.together(False)
        inside(x, y, letters)

    end(45, 140, "An idea")
    step(115, 140, "Write a little")
    question(190, 140, "Is it fun?")
    step(190, 75, "Try it on a friend")
    step(115, 75, "Take a walk")
    end(260, 75, "Give it away")
    d.layer = grey
    d.arrow(70, 140, RIGHT, 90, 140, LEFT)
    d.arrow(140, 140, RIGHT, 160, 140, LEFT)
    d.arrow(190, 120, DOWN, 190, 85, UP)
    d.arrow(215, 75, RIGHT, 235, 75, LEFT)
    d.arrow(165, 75, LEFT, 140, 75, RIGHT)
    d.arrow(115, 85, UP, 115, 130, DOWN)
    d.arrow(190, 160, UP, 115, 150, UP)
    d.layer = words
    d.text(193, 110, 12, "yes", look=ITALIC)
    d.text(146, 174, 12, "not yet", look=ITALIC)
    d.text(218, 78, 12, "it is", look=ITALIC)
    d.text(142, 78, 12, "hm ...", look=ITALIC)
    d.text(20, 183, 24, "How a Game Is Made", font=SERIF, look=BOLD)
    return d


def main(folder):
    os.makedirs(folder, exist_ok=True)
    shelf().save(os.path.join(folder, "shelf.n68d"))
    bracket().save(os.path.join(folder, "bracket.n68d"))
    cabin().save(os.path.join(folder, "cabin.n68d"), 2)
    flowchart().save(os.path.join(folder, "flowchart.n68d"), 3)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "HD", "examples", "drawings"))
