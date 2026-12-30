#!/usr/bin/env python3
"""Makes the ready parts of Draft's box (HD/system/parts/<kind>/<part>.n68d; the format is in the manual's
chapter on the assembler, "An .n68d file"):

    python3 tools/assets/system/make_parts.py

Each is drawn round the place it is held by, 0, 0, in millimetres: the things at their real size, the signs
(electrical ones, those of flow charts) at their size on paper. A bolt's and a nut's measures are ISO 4017's
and 4032's, a washer's ISO 7089's."""
import math
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
sys.path.insert(0, os.path.join(ROOT, "tools", "assets", "examples", "drawings"))
from make_drawings import (A4, ARC, BOLD, CENTRE, CIRCLE, DASHED, LINE, MEASURE, RECT, TEXT, THICK, THIN,  # noqa: E402
                           Drawing)

SHEET = {A4: (297, 210)}
SCALES = (1, 2, 5, 10, 20, 50, 100)
parts = []


def part(kind, name, sign=0):
    """The function under it draws that part: d is its drawing."""
    def of(draw):
        parts.append((kind, name, sign, draw))
        return draw
    return of


def reach(d):
    """How far its points go: left, bottom, right, top (a circle's all round)."""
    xs, ys = [], []
    for kind, _, _, x1, y1, x2, y2, x3, y3, *_ in d.items:
        if kind == CIRCLE:
            xs += [x1 - x2, x1 + x2]
            ys += [y1 - x2, y1 + x2]
        else:
            points = {LINE: 2, RECT: 2, ARC: 3, MEASURE: 3, TEXT: 1}[kind]
            xs += (x1, x2, x3)[:points]
            ys += (y1, y2, y3)[:points]
    return min(xs), min(ys), max(xs), max(ys)


def save(folder, kind, name, sign, draw):
    d = Drawing(A4, 1, 5 if sign else 10)
    draw(d)
    left, bottom, right, top = reach(d)
    w, h = SHEET[A4]
    d.scale = 1 if sign else next(s for s in SCALES if right - left < 80 * w * s and top - bottom < 80 * h * s)
    d.grid *= d.scale
    step = round(d.grid * 100)                                      # in the middle of its sheet, on the grid
    x = round((w * d.scale * 50 - (left + right) / 2) / step) * step
    y = round((h * d.scale * 50 - (bottom + top) / 2) / step) * step
    moved = []
    for kind_, style, zero, *v, layer, group, pattern in d.items:
        points = 1 if kind_ in (CIRCLE, TEXT) else 2 if kind_ in (LINE, RECT) else 3
        for i in range(points):
            v[2 * i] += x
            v[2 * i + 1] += y
        moved.append((kind_, style, zero, *v, layer, group, pattern))
    d.items = moved
    os.makedirs(os.path.join(folder, kind), exist_ok=True)
    d.save(os.path.join(folder, kind, name + ".n68d"), 2 if d.letters else 1, sign, (x, y))


def lines(d, points, style=THICK, closed=False):
    for a, b in zip(points, points[1:] + points[:1] if closed else points[1:]):
        d.line(*a, *b, style)


def middle(d, x, y, r, style=THIN):
    """A round thing's cross of centre lines."""
    d.line(x - r, y, x + r, y, CENTRE)
    d.line(x, y - r, x, y + r, CENTRE)


def rounded(d, x, y, w, h, r, style=THICK):
    d.line(x + r, y, x + w - r, y, style)
    d.line(x + w, y + r, x + w, y + h - r, style)
    d.line(x + w - r, y + h, x + r, y + h, style)
    d.line(x, y + h - r, x, y + r, style)
    for a, b, begin in ((x + w - r, y + r, 270), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        d.arc(a, b, r, begin, begin + 90, style)


# ── Doors and windows, from above: held at the hinge, or at the lower left ────────────────────────────

OPENINGS = "Doors and Windows"


def leaf(d, x, wide, way):
    """A door open a quarter, its hinge at x, to the right (1) or to the left (-1)."""
    d.rect(min(x, x + way * 40), 0, 40, wide)
    d.arc(x, 0, wide, 0 if way > 0 else 90, 90 if way > 0 else 180, THIN)


for size in (700, 800, 900, 1000):
    @part(OPENINGS, f"Door {size}")
    def door(d, w=size):
        leaf(d, 0, w, 1)
        d.line(0, 0, w, 0, THIN)

for size in (1400, 1800):
    @part(OPENINGS, f"Double Door {size}")
    def double(d, w=size):
        leaf(d, 0, w / 2, 1)
        leaf(d, w, w / 2, -1)
        d.line(0, 0, w, 0, THIN)


@part(OPENINGS, "Sliding Door 900")
def sliding(d):
    d.rect(300, 0, 900, 40)
    d.line(0, 0, 0, 100)
    d.line(900, 40, 900, 100)
    d.line(0, 100, 900, 100, THIN)
    d.line(0, 0, 300, 0, THIN)
    d.rect(900, 0, 900, 40, DASHED)
    lines(d, [(980, 100), (1280, 100), (1200, 130)], THIN)
    d.line(1280, 100, 1200, 70, THIN)


for size in (600, 900, 1200, 1800):
    @part(OPENINGS, f"Window {size}")
    def window(d, w=size):
        d.rect(0, 0, w, 100)
        d.line(0, 35, w, 35, THIN)
        d.line(0, 65, w, 65, THIN)
        for post in range(1, w // 600):
            d.rect(w * post / (w // 600) - 25, 0, 50, 100)


@part(OPENINGS, "Stairs 900")
def stairs(d):
    d.rect(0, 0, 900, 13 * 250)
    for step in range(1, 13):
        d.line(0, step * 250, 900, step * 250, THIN)
    d.line(450, 100, 450, 3100, THIN)
    lines(d, [(380, 2950), (450, 3100), (520, 2950)], THIN)


@part(OPENINGS, "Spiral Stairs")
def spiral(d):
    d.circle(0, 0, 800)
    d.circle(0, 0, 80)
    for a in range(0, 360, 30):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        d.line(80 * x, 80 * y, 800 * x, 800 * y, THIN)


# ── Furniture, from above: held at the lower left, round things at the middle ─────────────────────────

FURNITURE = "Furniture"


def chair(d, x, y, way):
    """450 square, its middle at x, y, its back away from the table: way 0 up, 1 left, 2 down, 3 right."""
    s, b = 225, 60
    d.rect(x - s, y - s, 2 * s, 2 * s, THIN)
    edge = [(x - s, y + s - b, 2 * s, b), (x - s, y - s, b, 2 * s), (x - s, y - s, 2 * s, b), (x + s - b, y - s, b, 2 * s)][way]
    d.rect(*edge, THIN)


for size, pillows in ((900, 1), (1200, 1), (1600, 2), (1800, 2)):
    @part(FURNITURE, f"Bed {size}")
    def bed(d, w=size, n=pillows):
        d.rect(0, 0, w, 2000)
        for i in range(n):
            rounded(d, w * i / n + 90, 1550, w / n - 180, 380, 60, THIN)
        d.line(0, 1450, w, 1450, THIN)
        d.line(0, 1300, w, 1300, THIN)


@part(FURNITURE, "Chair")
def one_chair(d):
    chair(d, 225, 225, 0)


@part(FURNITURE, "Armchair")
def armchair(d):
    rounded(d, 0, 0, 850, 850, 100)
    d.line(150, 0, 150, 650, THIN)
    d.line(700, 0, 700, 650, THIN)
    d.line(150, 650, 700, 650, THIN)


for size, seats in ((1500, 2), (2000, 3)):
    @part(FURNITURE, f"Sofa {size}")
    def sofa(d, w=size, n=seats):
        rounded(d, 0, 0, w, 850, 100)
        d.line(150, 650, w - 150, 650, THIN)
        for i in range(n + 1):
            x = 150 + (w - 300) * i / n
            d.line(x, 0, x, 650, THIN)


@part(FURNITURE, "Table 1200")
def table(d):
    d.rect(0, 0, 1200, 800)


@part(FURNITURE, "Dining Table 4")
def dining4(d):
    d.rect(0, 0, 1200, 800)
    for x in (300, 900):
        chair(d, x, 800 + 200, 0)
        chair(d, x, -200, 2)


@part(FURNITURE, "Dining Table 6")
def dining6(d):
    d.rect(0, 0, 1800, 900)
    for x in (300, 900, 1500):
        chair(d, x, 900 + 200, 0)
        chair(d, x, -200, 2)


@part(FURNITURE, "Round Table 1100")
def round_table(d):
    d.circle(0, 0, 550)
    chair(d, 0, 750, 0)
    chair(d, -750, 0, 1)
    chair(d, 0, -750, 2)
    chair(d, 750, 0, 3)


@part(FURNITURE, "Coffee Table")
def coffee(d):
    rounded(d, 0, 0, 1100, 600, 80)


@part(FURNITURE, "Desk 1400")
def desk(d):
    d.rect(0, 0, 1400, 700)
    chair(d, 700, -150, 2)
    d.rect(450, 450, 500, 60, THIN)                                 # a screen and a keyboard
    d.rect(480, 200, 440, 150, THIN)


@part(FURNITURE, "Bookshelf 800")
def bookshelf(d):
    d.rect(0, 0, 800, 300)
    d.line(0, 280, 800, 280, THIN)
    d.line(20, 0, 20, 280, THIN)
    d.line(780, 0, 780, 280, THIN)


@part(FURNITURE, "Wardrobe 1200")
def wardrobe(d):
    d.rect(0, 0, 1200, 600)
    d.line(0, 300, 1200, 300, CENTRE)
    for x in range(100, 1200, 100):
        d.line(x, 90, x + 25 * (x // 100 % 3 - 1), 510, THIN)


@part(FURNITURE, "Television")
def television(d):
    d.rect(0, 0, 1500, 400)
    d.rect(150, 180, 1200, 60, THIN)


@part(FURNITURE, "Piano")
def piano(d):
    d.rect(0, 0, 1500, 600)
    d.rect(50, 0, 1400, 150, THIN)
    for i in range(1, 28):
        d.line(50 + 50 * i, 0, 50 + 50 * i, 150, THIN)


@part(FURNITURE, "Plant")
def plant(d):
    d.circle(0, 0, 150)
    for a in range(0, 360, 45):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        p, q = (300 * x, 300 * y), (180 * x, 180 * y)
        for side in (-60, 60):
            lines(d, [(0, 0), (q[0] - side * y, q[1] + side * x), p], THIN)


# ── Kitchen and bath, from above: held at the lower left, the wall behind them ────────────────────────

WET = "Kitchen and Bath"


@part(WET, "Sink 800")
def sink(d):
    d.rect(0, 0, 800, 600)
    rounded(d, 60, 90, 380, 420, 60)
    d.circle(250, 300, 25, THIN)
    d.circle(250, 550, 20, THIN)
    for x in range(520, 780, 50):
        d.line(x, 100, x, 500, THIN)


@part(WET, "Stove 600")
def stove(d):
    d.rect(0, 0, 600, 600)
    for x, y, r in ((160, 170, 90), (440, 170, 75), (160, 430, 75), (440, 430, 90)):
        d.circle(x, y, r, THIN)
    d.line(0, 50, 600, 50, THIN)


@part(WET, "Fridge 600")
def fridge(d):
    d.rect(0, 0, 600, 650)
    d.line(0, 60, 600, 60, THIN)
    for a in (0, 60, 120):
        x, y = 110 * math.cos(math.radians(a)), 110 * math.sin(math.radians(a))
        d.line(300 - x, 350 - y, 300 + x, 350 + y, THIN)


@part(WET, "Dishwasher 600")
def dishwasher(d):
    d.rect(0, 0, 600, 600)
    d.line(0, 50, 600, 50, THIN)
    d.circle(300, 320, 190, THIN)
    d.circle(300, 320, 120, THIN)


@part(WET, "Washing Machine")
def washing(d):
    d.rect(0, 0, 600, 600)
    d.line(0, 60, 600, 60, THIN)
    d.circle(300, 330, 200, THIN)
    for a in (90, 210, 330):
        d.arc(300 + 90 * math.cos(math.radians(a)), 330 + 90 * math.sin(math.radians(a)), 90, a, a + 150, THIN)


for size in (400, 600, 800):
    @part(WET, f"Cupboard {size}")
    def cupboard(d, w=size):
        d.rect(0, 0, w, 600)
        d.line(0, 20, w, 20, THIN)


@part(WET, "Bath 1700")
def bath(d):
    d.rect(0, 0, 1700, 750)
    rounded(d, 70, 70, 1560, 610, 200, THIN)
    d.circle(300, 375, 30, THIN)
    d.circle(110, 375, 20, THIN)


@part(WET, "Shower 900")
def shower(d):
    d.rect(0, 0, 900, 900)
    d.line(0, 0, 900, 900, THIN)
    d.line(0, 900, 900, 0, THIN)
    d.circle(450, 450, 50, THIN)


@part(WET, "Basin 600")
def basin(d):
    d.rect(0, 0, 600, 450)
    rounded(d, 70, 50, 460, 290, 130, THIN)
    d.circle(300, 200, 20, THIN)
    d.circle(300, 390, 20, THIN)


@part(WET, "Toilet")
def toilet(d):
    d.rect(0, 480, 380, 180)
    d.arc(190, 180, 180, 180, 360)
    d.line(10, 180, 40, 480)
    d.line(370, 180, 340, 480)
    d.arc(190, 200, 120, 180, 360, THIN)
    d.arc(190, 330, 120, 0, 180, THIN)
    d.line(70, 200, 70, 330, THIN)
    d.line(310, 200, 310, 330, THIN)


# ── The garden and the street, from above: held at the middle ─────────────────────────────────────────

GARDEN = "Garden and Street"

for size in (3, 5, 8):
    @part(GARDEN, f"Tree {size} m")
    def tree(d, r=size * 500):
        n = 9
        for i in range(n):                                          # a crown of arcs
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            m, inner = (a + b) / 2, r * 0.86
            d.add(ARC, THICK, inner * math.cos(a), inner * math.sin(a), inner * math.cos(b), inner * math.sin(b), r * math.cos(m), r * math.sin(m))
            if i % 3 == 0:
                d.line(r * 0.12 * math.cos(m), r * 0.12 * math.sin(m), r * 0.62 * math.cos(m), r * 0.62 * math.sin(m), THIN)
        d.circle(0, 0, r * 0.07, THIN)


@part(GARDEN, "Fir 4 m")
def fir(d):
    d.circle(0, 0, 80, THIN)
    for i in range(16):
        a = math.radians(i * 22.5)
        r = 2000 if i % 2 == 0 else 1300
        b = math.radians((i + 1) * 22.5)
        q = 1300 if i % 2 == 0 else 2000
        d.line(r * math.cos(a), r * math.sin(a), q * math.cos(b), q * math.sin(b))
        if i % 2 == 0:
            d.line(300 * math.cos(a), 300 * math.sin(a), 1700 * math.cos(a), 1700 * math.sin(a), THIN)


@part(GARDEN, "Bush 1 m")
def bush(d):
    for i in range(6):
        a, b = math.radians(i * 60), math.radians((i + 1) * 60)
        m = (a + b) / 2
        d.add(ARC, THICK, 400 * math.cos(a), 400 * math.sin(a), 400 * math.cos(b), 400 * math.sin(b), 500 * math.cos(m), 500 * math.sin(m))
    d.circle(0, 0, 200, DASHED)


@part(GARDEN, "Car 4.5 m")
def car(d):
    rounded(d, -900, -2250, 1800, 4500, 350)
    lines(d, [(-750, 850), (-620, 350), (620, 350), (750, 850)], THIN)       # the windscreen
    d.arc(0, -350, 1415, 58, 122, THIN)
    lines(d, [(-740, -1500), (-620, -1150), (620, -1150), (740, -1500), (-740, -1500)], THIN)
    d.line(-620, 350, -620, -1150, THIN)
    d.line(620, 350, 620, -1150, THIN)
    d.rect(-1050, 500, 150, 120, THIN)
    d.rect(900, 500, 150, 120, THIN)


@part(GARDEN, "Bicycle")
def bicycle(d):
    d.rect(-25, 200, 50, 680)
    d.rect(-25, -880, 50, 680)
    d.line(0, -200, 0, 300)
    d.line(-300, 330, 300, 330)
    d.line(-300, 330, -330, 220)
    d.line(300, 330, 330, 220)
    d.arc(0, -330, 90, 180, 360, THIN)
    lines(d, [(-90, -330), (-25, -100), (25, -100), (90, -330)], THIN)


@part(GARDEN, "Bench")
def bench(d):
    d.rect(-750, -225, 1500, 450)
    for y in (-110, 5, 120):
        d.line(-750, y, 750, y, THIN)


@part(GARDEN, "Garden Table")
def garden_table(d):
    d.rect(-900, -375, 1800, 750)
    for y in (-190, 0, 190):
        d.line(-900, y, 900, y, THIN)
    d.rect(-900, 525, 1800, 280)
    d.rect(-900, -805, 1800, 280)


@part(GARDEN, "North", 1)
def north(d):
    d.circle(0, 0, 7.5, THIN)
    lines(d, [(0, 10), (-4, -6), (0, -3), (4, -6)], THICK, True)
    d.line(0, 10, 0, -3, THIN)
    d.text(-1.9, 11.5, 14, "N", look=BOLD)


# ── Screws, held under the head; nuts and washers from above at their middle, from the side on top ────

SCREWS = "Screws and Nuts"
BOLTS = {6: (10, 4, 5.2, 12, 6.4, 1.6), 8: (13, 5.3, 6.8, 16, 8.4, 1.6), 10: (16, 6.4, 8.4, 20, 10.5, 2),
         12: (18, 7.5, 10.8, 24, 13, 2.5)}                          # over the flats, the head, the nut, a washer


def shank(d, dia, long, thread):
    """Down from 0, 0, threaded at its end, its middle line."""
    r, core, tip = dia / 2, dia * 0.42, dia * 0.12
    d.line(-r, 0, -r, -long + tip)
    d.line(r, 0, r, -long + tip)
    lines(d, [(-r, -long + tip), (-core, -long), (core, -long), (r, -long + tip)])
    d.line(-r, -long + tip, r, -long + tip)
    if thread < long:
        d.line(-r, -long + thread, r, -long + thread)
    for side in (-core, core):
        d.line(side, -long + min(thread, long), side, -long, THIN)


def facets(d, flats, y, high):
    """A six-sided head or nut from the side, a corner to the left and one to the right."""
    e = flats / math.cos(math.radians(30)) / 2
    d.rect(-e, y, 2 * e, high)
    d.line(-e / 2, y, -e / 2, y + high)
    d.line(e / 2, y, e / 2, y + high)
    return e


for dia, long in ((6, 20), (6, 40), (8, 30), (8, 50), (10, 40), (10, 60), (12, 50), (12, 80)):
    @part(SCREWS, f"M{dia} x {long}")
    def bolt(d, m=dia, length=long):
        flats, head = BOLTS[m][:2]
        facets(d, flats, 0, head)
        shank(d, m, length, min(length, 2 * m + 6))
        d.line(0, head + 3, 0, -length - 3, CENTRE)

for dia, long in ((6, 20), (8, 30)):
    @part(SCREWS, f"M{dia} x {long} Cap")
    def cap(d, m=dia, length=long):
        d.rect(-m * 0.79, 0, m * 1.58, m)
        for side in (-1, 1):                                        # the socket in its head, not seen
            d.line(side * m * 0.45, m, side * m * 0.45, m * 0.5, DASHED)
        d.line(-m * 0.45, m * 0.5, m * 0.45, m * 0.5, DASHED)
        shank(d, m, length, min(length, 2 * m + 12))
        d.line(0, m + 3, 0, -length - 3, CENTRE)

for dia in BOLTS:
    @part(SCREWS, f"M{dia} Nut")
    def nut(d, m=dia):
        e = BOLTS[m][0] / math.cos(math.radians(30)) / 2
        lines(d, [(e * math.cos(math.radians(a)), e * math.sin(math.radians(a))) for a in range(0, 360, 60)], THICK, True)
        d.circle(0, 0, BOLTS[m][0] / 2 * 0.95, THIN)
        d.circle(0, 0, m * 0.42)
        d.arc(0, 0, m / 2, 100, 370, THIN)
        middle(d, 0, 0, e + 2)

    @part(SCREWS, f"M{dia} Nut Side")
    def nut_side(d, m=dia):
        high = BOLTS[m][2]
        facets(d, BOLTS[m][0], -high, high)
        d.line(0, 3, 0, -high - 3, CENTRE)

    @part(SCREWS, f"M{dia} Washer")
    def washer(d, m=dia):
        d.circle(0, 0, BOLTS[m][3] / 2)
        d.circle(0, 0, BOLTS[m][4] / 2)
        middle(d, 0, 0, BOLTS[m][3] / 2 + 2)

    @part(SCREWS, f"M{dia} Washer Side")
    def washer_side(d, m=dia):
        d.rect(-BOLTS[m][3] / 2, -BOLTS[m][5], BOLTS[m][3], BOLTS[m][5])
        d.line(0, 2, 0, -BOLTS[m][5] - 2, CENTRE)

for dia, long in ((4, 40), (5, 60), (6, 90)):
    @part(SCREWS, f"Wood {dia} x {long}")
    def wood(d, m=dia, length=long):
        head, deep, r, core = m, m * 0.62, m / 2, m * 0.32          # held at the wood's face: its head in it
        lines(d, [(-head, 0), (head, 0), (r * 0.75, -deep), (r * 0.75, -length * 0.4), (core, -length * 0.4),
                  (core, -length + 1.8 * m), (0, -length), (-core, -length + 1.8 * m), (-core, -length * 0.4),
                  (-r * 0.75, -length * 0.4), (-r * 0.75, -deep)], THICK, True)
        y, pitch = -length * 0.4 - m * 0.3, m * 0.55
        while y - pitch > -length + 1.8 * m:                        # its thread
            d.line(-r, y - pitch / 2, r, y, THIN)
            y -= pitch
        d.line(0, 3, 0, -length - 3, CENTRE)

for dia, long in ((2, 40), (3, 75)):
    @part(SCREWS, f"Nail {dia} x {long}")
    def nail(d, m=dia, length=long):
        d.rect(-m, 0, 2 * m, m * 0.4)
        lines(d, [(-m / 2, 0), (-m / 2, -length + 1.6 * m), (0, -length), (m / 2, -length + 1.6 * m), (m / 2, 0)])


# ── Electrical signs, on paper: held at the first lead's end; the leads end 5 mm from each other ──────

WIRES = "Electrical"


def leads(d, a, b, long=20):
    d.line(0, 0, a, 0)
    d.line(b, 0, long, 0)


def arrow(d, x1, y1, x2, y2, head=1.6, style=THIN):
    d.line(x1, y1, x2, y2, style)
    a = math.atan2(y1 - y2, x1 - x2)
    for side in (-0.4, 0.4):
        d.line(x2, y2, x2 + head * math.cos(a + side), y2 + head * math.sin(a + side), style)


@part(WIRES, "Resistor", 1)
def resistor(d):
    leads(d, 5, 15)
    d.rect(5, -2, 10, 4)


@part(WIRES, "Potentiometer", 1)
def potentiometer(d):
    resistor(d)
    d.line(10, 10, 10, 5)
    arrow(d, 10, 6, 10, 2, 1.8, THICK)


@part(WIRES, "Capacitor", 1)
def capacitor(d):
    leads(d, 9, 11)
    d.line(9, -4, 9, 4)
    d.line(11, -4, 11, 4)


@part(WIRES, "Electrolytic", 1)
def electrolytic(d):
    leads(d, 8.5, 11.5)
    d.rect(8.5, -4, 1.2, 8)
    d.line(11.5, -4, 11.5, 4)
    d.line(5.5, 2.5, 7.5, 2.5, THIN)
    d.line(6.5, 1.5, 6.5, 3.5, THIN)


@part(WIRES, "Coil", 1)
def coil(d):
    leads(d, 5, 15)
    for i in range(4):
        d.arc(6.25 + 2.5 * i, 0, 1.25, 0, 180)


def diode(d):
    leads(d, 7.5, 12.5)
    lines(d, [(7.5, 3), (12.5, 0), (7.5, -3)], THICK, True)
    d.line(12.5, -3, 12.5, 3)


part(WIRES, "Diode", 1)(diode)


@part(WIRES, "LED", 1)
def led(d):
    diode(d)
    arrow(d, 10, 3.5, 13, 7.5)
    arrow(d, 12.5, 3.5, 15.5, 7.5)


@part(WIRES, "Zener Diode", 1)
def zener(d):
    diode(d)
    d.line(12.5, 3, 11.2, 3)
    d.line(12.5, -3, 13.8, -3)


def transistor(d, out):
    d.circle(7.5, 0, 6, THIN)
    d.line(0, 0, 5, 0)
    d.line(5, -3.5, 5, 3.5)
    lines(d, [(5, 1.5), (10, 5), (10, 10)])
    lines(d, [(5, -1.5), (10, -5), (10, -10)])
    if out:
        arrow(d, 6, -2.2, 9.2, -4.45, 2)
    else:
        arrow(d, 9.2, -4.45, 6, -2.2, 2)


part(WIRES, "Transistor NPN", 1)(lambda d: transistor(d, True))
part(WIRES, "Transistor PNP", 1)(lambda d: transistor(d, False))


@part(WIRES, "Battery", 1)
def battery(d):
    leads(d, 7.5, 12.5)
    for x, r in ((7.5, 4), (9, 2), (11, 4), (12.5, 2)):
        d.line(x, -r, x, r)
    d.line(9, 0, 11, 0, DASHED)
    d.line(4.5, 2.5, 6.5, 2.5, THIN)
    d.line(5.5, 1.5, 5.5, 3.5, THIN)


@part(WIRES, "Switch", 1)
def switch(d):
    leads(d, 5, 15)
    d.line(5, 0, 14, 5)


@part(WIRES, "Push Button", 1)
def push(d):
    leads(d, 5, 15)
    d.circle(5.6, 0, 0.6)
    d.circle(14.4, 0, 0.6)
    d.line(4.5, 2.5, 15.5, 2.5)
    d.line(10, 2.5, 10, 5.5)
    d.line(8, 5.5, 12, 5.5)


@part(WIRES, "Lamp", 1)
def lamp(d):
    leads(d, 6, 14)
    d.circle(10, 0, 4)
    s = 4 * math.sqrt(0.5)
    d.line(10 - s, -s, 10 + s, s)
    d.line(10 - s, s, 10 + s, -s)


@part(WIRES, "Fuse", 1)
def fuse(d):
    d.line(0, 0, 20, 0)
    d.rect(5, -1.5, 10, 3)


for sign, letter in (("Motor", "M"), ("Voltmeter", "V"), ("Ammeter", "A")):
    @part(WIRES, sign, 1)
    def meter(d, of=letter):
        leads(d, 5.5, 14.5)
        d.circle(10, 0, 4.5)
        d.text(10 - (2.05 if of == "M" else 1.65), -1.75, 14, of)


@part(WIRES, "Earth", 1)
def earth(d):
    d.line(0, 0, 0, -5)
    for y, r in ((-5, 4), (-6.5, 2.5), (-8, 1)):
        d.line(-r, y, r, y)


@part(WIRES, "Join", 1)
def join(d):
    for r in (0.25, 0.5, 0.75):
        d.circle(0, 0, r)


@part(WIRES, "Loudspeaker", 1)
def loudspeaker(d):
    d.line(0, 0, 5, 0)
    d.line(0, -5, 5, -5)
    d.rect(5, -6, 3, 7)
    lines(d, [(8, 1), (12, 5), (12, -10), (8, -6)])


@part(WIRES, "Amplifier", 1)
def amplifier(d):
    lines(d, [(5, 5), (25, -5), (5, -15)], THICK, True)
    d.line(0, 0, 5, 0)
    d.line(0, -10, 5, -10)
    d.line(25, -5, 30, -5)
    d.line(6.5, 0, 9, 0, THIN)
    d.line(6.5, -10, 9, -10, THIN)
    d.line(7.75, -11.25, 7.75, -8.75, THIN)


for pins in (8, 14, 16, 40):
    @part(WIRES, f"Chip {pins}", 1)
    def chip(d, n=pins // 2):
        d.rect(5, -5 * n + 2.5, 20, 5 * n)
        d.arc(15, 2.5, 1.5, 180, 360, THIN)
        for i in range(n):
            d.line(0, -5 * i, 5, -5 * i)
            d.line(25, -5 * i, 30, -5 * i)


def gate(d, shape, no, other=False):
    """And or or, its inputs at 0, 0 and 0, -10, and what comes out between them."""
    y, h = -5, 7.5
    if shape == "and":
        lines(d, [(12.5, y + h), (5, y + h), (5, y - h), (12.5, y - h)])
        d.arc(12.5, y, h, -90, 90)
        end, begin = 20, 5
    else:
        back, wide = math.hypot(9.9, h), math.degrees(math.atan2(h, 9.9))    # its hollow side
        for x in (5, 2.8) if other else (5,):
            d.arc(x - 9.9, y, back, -wide, wide)
        for side in (1, -1):
            d.add(ARC, THICK, 5, y + side * h, 21, y, 15.3, y + side * 4.4)
        end, begin = 21, 5 - 9.9 + math.sqrt(back * back - 25)
        begin -= 2.2 if other else 0
    d.line(0, 0, begin, 0)
    d.line(0, -10, begin, -10)
    if no:
        d.circle(end + 0.9, y, 0.9)
        end += 1.8
    d.line(end, y, 25, y)


part(WIRES, "Gate And", 1)(lambda d: gate(d, "and", False))
part(WIRES, "Gate Nand", 1)(lambda d: gate(d, "and", True))
part(WIRES, "Gate Or", 1)(lambda d: gate(d, "or", False))
part(WIRES, "Gate Nor", 1)(lambda d: gate(d, "or", True))
part(WIRES, "Gate Xor", 1)(lambda d: gate(d, "or", False, True))


@part(WIRES, "Gate Not", 1)
def gate_not(d):
    lines(d, [(5, 4), (12, 0), (5, -4)], THICK, True)
    d.circle(12.9, 0, 0.9)
    d.line(0, 0, 5, 0)
    d.line(13.8, 0, 20, 0)


# ── Flow charts, on paper: held at the middle of the top, where the arrow comes ───────────────────────

FLOW = "Flow Charts"


@part(FLOW, "Start or Stop", 1)
def start(d):
    rounded(d, -20, -10, 40, 10, 5)


@part(FLOW, "Step", 1)
def step_(d):
    d.rect(-20, -15, 40, 15)


@part(FLOW, "Choice", 1)
def choice(d):
    lines(d, [(0, 0), (20, -10), (0, -20), (-20, -10)], THICK, True)


@part(FLOW, "In or Out", 1)
def in_out(d):
    lines(d, [(-15, 0), (25, 0), (15, -15), (-25, -15)], THICK, True)


@part(FLOW, "Subroutine", 1)
def subroutine(d):
    d.rect(-20, -15, 40, 15)
    d.line(-17.5, 0, -17.5, -15)
    d.line(17.5, 0, 17.5, -15)


@part(FLOW, "Document", 1)
def document(d):
    lines(d, [(-20, -15), (-20, 0), (20, 0), (20, -15)])
    d.add(ARC, THICK, -20, -15, 0, -15, -10, -17.5)
    d.add(ARC, THICK, 0, -15, 20, -15, 10, -12.5)


@part(FLOW, "Disk", 1)
def disk(d):
    d.add(ARC, THICK, -15, -2.5, 15, -2.5, 0, 0)
    d.add(ARC, THICK, -15, -2.5, 15, -2.5, 0, -5)
    d.add(ARC, THICK, -15, -17.5, 15, -17.5, 0, -20)
    d.line(-15, -2.5, -15, -17.5)
    d.line(15, -2.5, 15, -17.5)


@part(FLOW, "Connector", 1)
def connector(d):
    d.circle(0, -5, 5)


for sign, x, y in (("Arrow Down", 0, -10), ("Arrow Right", 10, 0), ("Arrow Left", -10, 0), ("Arrow Up", 0, 10)):
    @part(FLOW, sign, 1)
    def flow_arrow(d, to=(x, y)):
        arrow(d, 0, 0, *to, 2.5, THICK)


def main(folder):
    for p in parts:
        save(folder, *p)
    print(f"{len(parts)} parts of {len({p[0] for p in parts})} kinds")


main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "HD", "system", "parts"))
