#!/usr/bin/env python3
"""Makes HD/examples/drawings/house.dxf, a small house from above in metres, as a CAD program would save it: walls as
closed lines, doors and windows as blocks (turned, mirrored and stretched), layers of its own names, and two measures.

    python3 tools/assets/examples/drawings/make_house.py

It is written with the words of DXF for AutoCAD release 12, which every program reads."""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..")
out = []


def put(*pairs):
    for code, value in zip(pairs[::2], pairs[1::2]):
        out.append(f"{code}\n{value:g}" if isinstance(value, float) else f"{code}\n{value}")


def line(layer, x1, y1, x2, y2):
    put(0, "LINE", 8, layer, 10, float(x1), 20, float(y1), 11, float(x2), 21, float(y2))


def circle(layer, x, y, r):
    put(0, "CIRCLE", 8, layer, 10, float(x), 20, float(y), 40, float(r))


def arc(layer, x, y, r, start, end):
    put(0, "ARC", 8, layer, 10, float(x), 20, float(y), 40, float(r), 50, float(start), 51, float(end))


def poly(layer, points, closed=True):
    """Lines from place to place; a third number is a bulge: an arc on to the next."""
    put(0, "POLYLINE", 8, layer, 66, 1, 70, int(closed))
    for x, y, *bulge in points:
        put(0, "VERTEX", 8, layer, 10, float(x), 20, float(y), *((42, float(bulge[0])) if bulge else ()))
    put(0, "SEQEND", 8, layer)


def box(layer, x1, y1, x2, y2):
    poly(layer, [(x1, y1), (x2, y1), (x2, y2), (x1, y2)])


def text(layer, x, y, high, letters, turned=0):
    put(0, "TEXT", 8, layer, 10, float(x), 20, float(y), 40, float(high), 1, letters, 50, float(turned), 72, 1, 11, float(x), 21, float(y))


def insert(layer, name, x, y, sx=1, sy=1, turned=0):
    put(0, "INSERT", 8, layer, 2, name, 10, float(x), 20, float(y), 41, float(sx), 42, float(sy), 50, float(turned))


def block(name, draw):
    put(0, "BLOCK", 8, "0", 2, name, 70, 1 if name[0] == "*" else 0, 10, 0.0, 20, 0.0, 3, name)
    draw()
    put(0, "ENDBLK", 8, "0")


def door():                                         # a metre wide: shut along x, open along y
    line("0", 0, 0, 0, 1)
    arc("0", 0, 0, 1, 0, 90)


def window():                                       # a metre wide, in a wall of 0.2
    for y in (0, 0.1, 0.2):
        line("0", 0, y, 1, y)


def chair():                                        # its back up
    poly("0", [(-0.2, -0.2), (0.2, -0.2), (0.22, 0.2, 0.3), (-0.22, 0.2)])
    line("0", -0.2, 0.14, 0.2, 0.14)


def across():                                       # the measure below, its picture as CAD programs keep it
    for x in (0, 8.4):
        line("0", x, -0.5, x, -1.1)
    line("0", 0, -1, 8.4, -1)
    for x in (0, 8.4):
        line("0", x - 0.08, -1.08, x + 0.08, -0.92)
    text("0", 4.2, -0.93, 0.16, "8.40 m")


def up():
    for y in (0, 6.4):
        line("0", -0.5, y, -1.1, y)
    line("0", -1, 0, -1, 6.4)
    for y in (0, 6.4):
        line("0", -1.08, y - 0.08, -0.92, y + 0.08)
    text("0", -1.07, 3.2, 0.16, "6.40 m", 90)


put(999, "A small house, made by tools/assets/examples/drawings/make_house.py")
put(0, "SECTION", 2, "HEADER", 9, "$ACADVER", 1, "AC1009", 9, "$INSUNITS", 70, 6, 0, "ENDSEC")
LAYERS = [("Walls", 7, "CONTINUOUS", 50), ("Doors", 1, "CONTINUOUS", 25), ("Windows", 5, "CONTINUOUS", 25),
          ("Furniture", 8, "CONTINUOUS", 13), ("Bath", 4, "CONTINUOUS", 13), ("Roof", 30, "DASHED", 13), ("Words", 3, "CONTINUOUS", 25)]
put(0, "SECTION", 2, "TABLES", 0, "TABLE", 2, "LTYPE", 70, 2)
put(0, "LTYPE", 2, "CONTINUOUS", 70, 0, 3, "Solid line", 72, 65, 73, 0, 40, 0.0)
put(0, "LTYPE", 2, "DASHED", 70, 0, 3, "__ __ __", 72, 65, 73, 2, 40, 0.3, 49, 0.2, 49, -0.1, 0, "ENDTAB")
put(0, "TABLE", 2, "LAYER", 70, len(LAYERS))
for name, colour, kind, _ in LAYERS:
    put(0, "LAYER", 2, name, 70, 0, 62, colour, 6, kind)
put(0, "ENDTAB", 0, "ENDSEC", 0, "SECTION", 2, "BLOCKS")
for name, draw in (("DOOR", door), ("WINDOW", window), ("CHAIR", chair), ("*D1", across), ("*D2", up)):
    block(name, draw)
put(0, "ENDSEC", 0, "SECTION", 2, "ENTITIES")

for wall in ([(0, 0), (1, 0), (1, .2), (.2, .2), (.2, 2.2), (0, 2.2)],
             [(2.6, 0), (3.6, 0), (3.6, .2), (2.6, .2)],
             [(4.5, 0), (6, 0), (6, .2), (5.1, .2), (5.1, 1.2), (5, 1.2), (5, .2), (4.5, .2)],
             [(7.4, 0), (8.4, 0), (8.4, 6.4), (7, 6.4), (7, 6.2), (8.2, 6.2), (8.2, 3.7), (5.1, 3.7), (5.1, 4.4), (5, 4.4),
              (5, 2), (5.1, 2), (5.1, 3.6), (8.2, 3.6), (8.2, .2), (7.4, .2)],
             [(3.2, 6.2), (5, 6.2), (5, 5.2), (5.1, 5.2), (5.1, 6.2), (6.2, 6.2), (6.2, 6.4), (3.2, 6.4)],
             [(0, 4.2), (.2, 4.2), (.2, 6.2), (1.2, 6.2), (1.2, 6.4), (0, 6.4)]):
    poly("Walls", wall)
insert("Doors", "DOOR", 3.6, .2, .9, .9)                            # in from the garden,
insert("Doors", "DOOR", 5.1, 1.2, .8, -.8, 90)                      # to the bedroom (mirrored),
insert("Doors", "DOOR", 5.1, 5.2, .8, .8, 270)                      # to the bath
for x, wide in ((1, 1.6), (6, 1.4)):
    insert("Windows", "WINDOW", x, 0, wide)
for x, wide in ((1.2, 2), (6.2, .8)):
    insert("Windows", "WINDOW", x, 6.2, wide)
insert("Windows", "WINDOW", .2, 2.2, 2, 1, 90)
circle("Furniture", 1.9, 2.3, .6)                                   # the round table and its chairs
for x, y, turned in ((1.9, 3.15, 0), (1.05, 2.3, 90), (1.9, 1.45, 180), (2.75, 2.3, 270)):
    insert("Furniture", "CHAIR", x, y, 1, 1, turned)
box("Furniture", 3.3, 5.6, 5, 6.2)                                  # the kitchen
box("Furniture", 3.4, 5.7, 3.9, 6.1)
for x in (4.3, 4.65):
    for y in (5.76, 6.04):
        circle("Furniture", x, y, .11)
poly("Furniture", [(.3, 4.8, -.4142), (.4, 4.9), (.4, 5.9), (.4, 6, -.4142), (.5, 6.1), (1.1, 6.1), (1.1, 4.7), (.4, 4.7, -.4142)])
box("Furniture", 6.2, .8, 8.2, 2.4)                                 # the bed
for y in (.9, 1.65):
    poly("Furniture", [(7.7, y), (8.05, y, .4142), (8.1, y + .05), (8.1, y + .6, .4142), (8.05, y + .65), (7.7, y + .65, .4142), (7.65, y + .6), (7.65, y + .05, .4142)])
line("Furniture", 7.4, .8, 7.4, 2.4)
box("Bath", 7.3, 3.7, 8.2, 4.6)                                     # the shower,
line("Bath", 7.3, 3.7, 8.2, 4.6)
line("Bath", 7.3, 4.6, 8.2, 3.7)
poly("Bath", [(5.4, 6.2), (5.4, 5.8, 1), (5.8, 5.8), (5.8, 6.2)])   # the toilet,
box("Bath", 5.38, 6.05, 5.82, 6.2)
poly("Bath", [(8.2, 5.2), (8.2, 5.8), (7.9, 5.8, .4142), (7.75, 5.65), (7.75, 5.35, .4142), (7.9, 5.2)])   # and the basin
box("Roof", -.4, -.4, 8.8, 6.8)
for x, y, name in ((2.7, 4.2, "Living room"), (6.6, 2.85, "Bedroom"), (6.6, 4.95, "Bath")):
    text("Words", x, y, .22, name)
for x, y, size in ((2.7, 3.9, "28.8 m²"), (6.6, 2.6, "10.5 m²"), (6.6, 4.68, "7.8 m²")):
    text("Words", x, y, .14, size.replace("²", "\\U+00B2"))
put(0, "DIMENSION", 8, "Words", 2, "*D1", 10, 8.4, 20, -1.0, 11, 4.2, 21, -.85, 70, 32, 13, 0.0, 23, 0.0, 14, 8.4, 24, 0.0)
put(0, "DIMENSION", 8, "Words", 2, "*D2", 10, -1.0, 20, 6.4, 11, -1.15, 21, 3.2, 70, 32, 13, 0.0, 23, 0.0, 14, 0.0, 24, 6.4, 50, 90.0)
put(0, "ENDSEC", 0, "EOF")

path = os.path.join(ROOT, "HD", "examples", "drawings", "house.dxf")
with open(path, "w", encoding="ascii", newline="\n") as f:
    f.write("\n".join(out) + "\n")
print(f"house.dxf: {os.path.getsize(path)} bytes")
