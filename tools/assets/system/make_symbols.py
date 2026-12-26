# Nova 68's symbols: scalable pictures in categories for Folio (and anything else that draws a
# Calamus vector picture), written as .cvg files into HD/system/symbols/<category>/<name>.cvg.
#
# Each symbol is drawn on a canvas 100 units across (y down) out of simple geometry: circles and
# ellipses as curves, arcs, stars, polygons, strokes (a line's outline as a shape), turned and
# mirrored. Folio fills a path non-zero, so solids that overlap join, and a hole is a contour wound
# the other way inside a solid; every contour here is wound as solid() or hole() says.
#
# A .cvg as Folio reads it: "CALAMUSCVG", the words 1000 and 3, a long (the bytes after the 22 of the
# head), the picture's width and height (only their ratio counts); then records: a word 4 (a path),
# a long its length, its box in the picture (x, y, width, height, 0–16384), a word 1 and how dark it
# is filled (%), a word 0/1 and how dark its line, two words 0, then its commands: 0 x y a move, 1 x y
# a line, 2 and three points a curve, 15 the end (points 0–16384 in the box).
#
# Run:  python3 tools/assets/system/make_symbols.py          (writes HD/system/symbols)
#       python3 tools/assets/system/make_symbols.py sheet    (and a sheet of them all, symbols.png)
import math, os, struct, sys, zlib

K = 0.5522847498                       # a quarter circle's curve: its control points this far out

# ── Contours: a list of segments, ('M', p) first, then ('L', p) and ('C', c1, c2, p); closed ──

def poly(pts):
    return [('M', pts[0])] + [('L', p) for p in pts[1:]]

def ellipse(cx, cy, rx, ry=None):
    ry = rx if ry is None else ry
    kx, ky = rx * K, ry * K
    return [('M', (cx + rx, cy)),
            ('C', (cx + rx, cy + ky), (cx + kx, cy + ry), (cx, cy + ry)),
            ('C', (cx - kx, cy + ry), (cx - rx, cy + ky), (cx - rx, cy)),
            ('C', (cx - rx, cy - ky), (cx - kx, cy - ry), (cx, cy - ry)),
            ('C', (cx + kx, cy - ry), (cx + rx, cy - ky), (cx + rx, cy))]

def circle(cx, cy, r):
    return ellipse(cx, cy, r, r)

def rect(x, y, w, h):
    return poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)])

def rrect(x, y, w, h, r):
    r = min(r, w / 2, h / 2)
    k = r * (1 - K)
    return [('M', (x + r, y)), ('L', (x + w - r, y)), ('C', (x + w - k, y), (x + w, y + k), (x + w, y + r)),
            ('L', (x + w, y + h - r)), ('C', (x + w, y + h - k), (x + w - k, y + h), (x + w - r, y + h)),
            ('L', (x + r, y + h)), ('C', (x + k, y + h), (x, y + h - k), (x, y + h - r)),
            ('L', (x, y + r)), ('C', (x, y + k), (x + k, y), (x + r, y))]

def arc_segs(cx, cy, r, a0, a1):
    """Curves along a circle from angle a0 to a1 (degrees, clockwise on the screen), no more than 90° each."""
    n = max(1, math.ceil(abs(a1 - a0) / 90))
    out = []
    for i in range(n):
        t0 = math.radians(a0 + (a1 - a0) * i / n)
        t1 = math.radians(a0 + (a1 - a0) * (i + 1) / n)
        k = 4 / 3 * math.tan((t1 - t0) / 4) * r
        p0 = (cx + r * math.cos(t0), cy + r * math.sin(t0))
        p3 = (cx + r * math.cos(t1), cy + r * math.sin(t1))
        c1 = (p0[0] - k * math.sin(t0), p0[1] + k * math.cos(t0))
        c2 = (p3[0] + k * math.sin(t1), p3[1] - k * math.cos(t1))
        out.append(('C', c1, c2, p3))
    return out

def at(cx, cy, r, a):
    return (cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a)))

def band(cx, cy, ro, ri, a0, a1):
    """A part of a ring: from a0 to a1 along the outside, back along the inside."""
    return [('M', at(cx, cy, ro, a0))] + arc_segs(cx, cy, ro, a0, a1) + \
           [('L', at(cx, cy, ri, a1))] + arc_segs(cx, cy, ri, a1, a0)

def star(cx, cy, ro, ri, n, turn=-90):
    pts = []
    for i in range(2 * n):
        pts.append(at(cx, cy, ro if i % 2 == 0 else ri, turn + i * 180 / n))
    return poly(pts)

def regular(cx, cy, r, n, turn=-90):
    return poly([at(cx, cy, r, turn + i * 360 / n) for i in range(n)])

def points(c):
    """A contour as a polygon (curves in short lines), for its area and its box."""
    out = []
    cur = None
    for s in c:
        if s[0] == 'M' or s[0] == 'L':
            out.append(s[1]); cur = s[1]
        else:
            p0, (c1, c2, p3) = cur, s[1:]
            for i in range(1, 9):
                t = i / 8; u = 1 - t
                out.append((u ** 3 * p0[0] + 3 * u * u * t * c1[0] + 3 * u * t * t * c2[0] + t ** 3 * p3[0],
                            u ** 3 * p0[1] + 3 * u * u * t * c1[1] + 3 * u * t * t * c2[1] + t ** 3 * p3[1]))
            cur = p3
    return out

def area(c):
    p = points(c)
    return sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p))) / 2

def reverse(c):
    """The same contour wound the other way."""
    pts = [c[0][1]]
    for s in c[1:]:
        pts.append(s[-1])
    out = [('M', pts[-1])]
    for i in range(len(c) - 1, 0, -1):
        s = c[i]
        if s[0] == 'L':
            out.append(('L', pts[i - 1]))
        else:
            out.append(('C', s[2], s[1], pts[i - 1]))
    return out

def solid(c):
    return c if area(c) > 0 else reverse(c)

def hole(c):
    return c if area(c) < 0 else reverse(c)

def mapc(c, f):
    return [(s[0],) + tuple(f(p) for p in s[1:]) for s in c]

def turn(c, deg, cx=50, cy=50):
    a = math.radians(deg); co, si = math.cos(a), math.sin(a)
    return mapc(c, lambda p: (cx + (p[0] - cx) * co - (p[1] - cy) * si, cy + (p[0] - cx) * si + (p[1] - cy) * co))

def move(c, dx, dy):
    return mapc(c, lambda p: (p[0] + dx, p[1] + dy))

def scale(c, s, cx=50, cy=50, sy=None):
    sy = s if sy is None else sy
    return mapc(c, lambda p: (cx + (p[0] - cx) * s, cy + (p[1] - cy) * sy))

def mirror(c, cx=50):
    return reverse(mapc(c, lambda p: (2 * cx - p[0], p[1])))

def bar(p, q, w):
    """A straight piece of a line w wide from p to q, square at its ends."""
    dx, dy = q[0] - p[0], q[1] - p[1]
    l = math.hypot(dx, dy) or 1
    nx, ny = -dy / l * w / 2, dx / l * w / 2
    return poly([(p[0] + nx, p[1] + ny), (q[0] + nx, q[1] + ny), (q[0] - nx, q[1] - ny), (p[0] - nx, p[1] - ny)])

def stroke(pts, w, ends=True):
    """A line through pts w wide, round at its joints (and at its ends): its pieces and circles, joined."""
    out = [solid(bar(pts[i], pts[i + 1], w)) for i in range(len(pts) - 1)]
    joints = pts if ends else pts[1:-1]
    out += [solid(circle(p[0], p[1], w / 2)) for p in joints]
    return out

def arc_pts(cx, cy, r, a0, a1, n=None):
    n = n or max(4, int(abs(a1 - a0) / 8))
    return [at(cx, cy, r, a0 + (a1 - a0) * i / n) for i in range(n + 1)]

def S(*cs):
    """Solids."""
    out = []
    for c in cs:
        if isinstance(c, list) and c and isinstance(c[0], list):
            out += [solid(x) for x in c]
        else:
            out.append(solid(c))
    return out

def H(*cs):
    """Holes."""
    out = []
    for c in cs:
        if isinstance(c, list) and c and isinstance(c[0], list):
            out += [hole(x) for x in c]
        else:
            out.append(hole(c))
    return out

BLACK = 100

# ── The symbols: each a list of (how dark %, [contours]) drawn in order ──

def arrow_right():
    return [(BLACK, S(poly([(6, 40), (54, 40), (54, 18), (94, 50), (54, 82), (54, 60), (6, 60)])))]

def turned(f, deg):
    return lambda: [(g, [turn(c, deg) for c in cs]) for g, cs in f()]

def arrow_both():
    return [(BLACK, S(poly([(4, 50), (30, 22), (30, 40), (70, 40), (70, 22), (96, 50), (70, 78), (70, 60), (30, 60), (30, 78)])))]

def arrow_round():
    cx, cy = 50, 52
    head = poly([at(cx, cy, 44, 14), at(cx, cy, 16, 14), (at(cx, cy, 30, 14)[0] + 2, at(cx, cy, 30, 14)[1] + 24)])
    return [(BLACK, S(band(cx, cy, 37, 23, 140, 380), head))]

def arrow_bent():
    return [(BLACK, S(poly([(14, 92), (14, 44), (20, 34), (30, 30), (62, 30), (62, 10), (94, 40), (62, 70), (62, 50), (36, 50), (34, 52), (34, 92)])))]

def chevrons():
    def chev(x):
        return poly([(x, 18), (x + 20, 18), (x + 44, 50), (x + 20, 82), (x, 82), (x + 24, 50)])
    return [(BLACK, S(chev(8), chev(48)))]

def arrow_in_circle():
    a = poly([(24, 44), (52, 44), (52, 28), (78, 50), (52, 72), (52, 56), (24, 56)])
    return [(BLACK, S(circle(50, 50, 46)) + H(a))]

def arrows_four():
    arm = poly([(50, 4), (66, 22), (56, 22), (56, 44), (44, 44), (44, 22), (34, 22)])
    return [(BLACK, S(*[turn(arm, d) for d in (0, 90, 180, 270)], rect(42, 42, 16, 16)))]

def star5():
    return [(BLACK, S(star(50, 53, 48, 19, 5)))]

def heart():
    return [(BLACK, S([('M', (50, 90)), ('C', (24, 70), (4, 52), (4, 31)), ('C', (4, 16), (16, 6), (29, 6)),
                       ('C', (39, 6), (46, 12), (50, 21)), ('C', (54, 12), (61, 6), (71, 6)),
                       ('C', (84, 6), (96, 16), (96, 31)), ('C', (96, 52), (76, 70), (50, 90))]))]

def diamond():
    return [(BLACK, S(poly([(50, 4), (90, 50), (50, 96), (10, 50)])))]

def hexagon():
    return [(BLACK, S(regular(50, 50, 46, 6, 0)))]

def burst():
    return [(BLACK, S(star(50, 50, 48, 37, 16)))]

def speech():
    return [(BLACK, S(rrect(4, 10, 92, 60, 14), poly([(22, 66), (40, 66), (16, 92)])))]

def thought():
    blob = [circle(50, 38, 26), circle(28, 44, 20), circle(72, 44, 20), circle(36, 28, 18), circle(64, 28, 18), ellipse(50, 50, 30, 16)]
    return [(BLACK, S(*blob, circle(22, 76, 7), circle(12, 90, 4.5)))]

def ring():
    return [(BLACK, S(circle(50, 50, 46)) + H(circle(50, 50, 30)))]

def ribbon():
    end = poly([(2, 40), (24, 40), (24, 68), (2, 68), (11, 54)])
    fold = poly([(16, 58), (24, 58), (24, 68)])
    return [(55, S(end, mirror(end))), (80, S(fold, mirror(fold))), (BLACK, S(rect(16, 30, 68, 28)))]

def warning():
    o = [(50, 6), (96, 88), (4, 88)]
    i = [(50, 24), (82, 80), (18, 80)]
    return [(BLACK, S(poly(o)) + H(poly(i)) + S(poly([(46, 40), (54, 40), (52.5, 62), (47.5, 62)]), circle(50, 70, 4.5)))]

def info():
    return [(BLACK, S(circle(50, 50, 46)) + H(circle(50, 26, 7), rrect(43, 40, 14, 38, 4)))]

def check():
    return [(BLACK, stroke([(14, 52), (38, 76), (86, 22)], 14))]

def cross():
    return [(BLACK, S(turn(rrect(42, 4, 16, 92, 4), 45), turn(rrect(42, 4, 16, 92, 4), -45)))]

def no_entry():
    return [(BLACK, S(circle(50, 50, 46)) + H(rect(18, 42, 64, 16)))]

def question():
    # (white over the disc: holes that overlap would fill again, non-zero)
    hook = band(50, 34, 20, 9, 160, 390)
    stem = poly([at(50, 34, 9, 380), at(50, 34, 20, 380), (56, 56), (56, 66), (44, 66), (44, 52)])
    return [(BLACK, S(circle(50, 50, 46))), (0, S(hook, stem, circle(50, 78, 6)))]

def plus():
    return [(BLACK, S(poly([(38, 8), (62, 8), (62, 38), (92, 38), (92, 62), (62, 62), (62, 92), (38, 92), (38, 62), (8, 62), (8, 38), (38, 38)])))]

def forbidden():
    slash = turn(rect(44, 8, 12, 84), 45)
    return [(BLACK, S(circle(50, 50, 46)) + H(circle(50, 50, 35)) + S(slash))]

def envelope():
    return [(BLACK, S(rect(6, 20, 88, 60)) + H(rect(12, 26, 76, 48)) + stroke([(10, 24), (50, 56), (90, 24)], 6))]

def pencil():
    body = poly([(30, 8), (70, 8), (70, 64), (30, 64)])
    wood = poly([(30, 64), (70, 64), (50, 94)])
    lead = poly([(43.3, 84), (56.7, 84), (50, 94)])
    rubber = rrect(30, 0, 40, 10, 4)
    band_ = rect(30, 8, 40, 4)
    def tilt(c):
        return turn(scale(c, 0.9), 40)
    return [(BLACK, [tilt(solid(rubber))]), (60, [tilt(solid(body))]), (BLACK, [tilt(solid(band_)), tilt(solid(rect(48, 12, 4, 52)))]),
            (15, [tilt(solid(wood))]), (BLACK, [tilt(solid(lead))])]

def scissors():
    # each blade from its ring through the pivot to its point, wide at the pivot, narrow at the point
    blade = [('M', (36, 64)), ('L', (44, 46)), ('C', (54, 30), (66, 16), (80, 4)), ('C', (74, 22), (64, 40), (56, 56)), ('L', (44, 70))]
    return [(BLACK, S(blade, mirror(blade), circle(30, 78, 16), circle(70, 78, 16)) + H(circle(30, 78, 9), circle(70, 78, 9)) + S(circle(50, 52, 4)) + H(circle(50, 52, 1.8)))]

def paperclip():
    pts = [(40, 72), (40, 28)] + arc_pts(51, 28, 11, 180, 360)[1:] + [(62, 80)] + arc_pts(45, 80, 17, 0, 180)[1:] + \
          [(28, 22)] + arc_pts(46, 22, 18, 180, 360)[1:] + [(64, 40)]
    return [(BLACK, stroke(pts, 6))]

def book():
    left = [('M', (50, 22)), ('C', (38, 14), (20, 12), (4, 16)), ('L', (4, 84)), ('C', (20, 80), (38, 82), (50, 90))]
    lines = [poly([(10, 28 + 10 * i), (42, 32 + 10 * i), (42, 35 + 10 * i), (10, 31 + 10 * i)]) for i in range(5)]
    return [(BLACK, S(left, mirror(left)) + H(*lines, *[mirror(c) for c in lines]))]

def clock():
    return [(BLACK, S(circle(50, 50, 46)) + H(circle(50, 50, 38)) + S(*[turn(rect(48, 14, 4, 8), d) for d in range(0, 360, 30)])
             + stroke([(50, 24), (50, 50), (68, 60)], 6))]

def bulb():
    glass = [('M', (36, 66)), ('C', (34, 56), (18, 48), (18, 34)), ('C', (18, 16), (32, 4), (50, 4)),
             ('C', (68, 4), (82, 16), (82, 34)), ('C', (82, 48), (66, 56), (64, 66))]
    return [(25, S(glass)), (BLACK, S(rrect(35, 68, 30, 6, 3), rrect(35, 76, 30, 6, 3), rrect(40, 84, 20, 8, 4)) + stroke([(42, 62), (44, 38), (50, 46), (56, 38), (58, 62)], 3))]

def magnifier():
    return [(BLACK, S(circle(40, 40, 32)) + H(circle(40, 40, 22)) + S(turn(rrect(37, 62, 14, 40, 6), -45, 40, 40)))]

def calendar():
    out = S(rrect(8, 14, 84, 80, 6)) + H(rect(16, 36, 68, 50)) + S(rrect(24, 6, 8, 18, 4), rrect(68, 6, 8, 18, 4))
    for r in range(3):
        for c in range(4):
            out += S(rect(20 + c * 16, 40 + r * 15, 12, 10))
    return [(BLACK, out)]

def sun():
    rays = [turn(poly([(46, 18), (54, 18), (50, 2)]), d) for d in range(0, 360, 45)]
    return [(BLACK, S(circle(50, 50, 24), *rays))]

def moon():
    # a crescent: the outside of one circle and the inside of another, meeting where they cross
    r1, r2, d = 42, 36, 24
    x = (d * d + r1 * r1 - r2 * r2) / (2 * d)
    a1 = math.degrees(math.acos(x / r1))
    a2 = math.degrees(math.acos((x - d) / r2))
    c1, c2 = (46, 50), (46 + d * math.cos(math.radians(-30)), 50 + d * math.sin(math.radians(-30)))
    t = -30
    c = [('M', at(*c1, r1, t + a1))] + arc_segs(*c1, r1, t + a1, t + 360 - a1) + arc_segs(*c2, r2, t + 360 - a2, t + a2)
    return [(BLACK, S(c))]

def cloud_shape(dy=0):
    return [move(c, 0, dy) for c in (circle(34, 52, 18), circle(56, 40, 24), circle(76, 56, 16), rrect(16, 52, 76, 22, 11))]

def cloud():
    return [(BLACK, S(*cloud_shape(4)))]

def drop(cx, cy, r):
    return [('M', (cx, cy - 2.4 * r)), ('C', (cx + r * 0.4, cy - 1.4 * r), (cx + r, cy - 0.8 * r), (cx + r, cy)),
            ('C', (cx + r, cy + r * K), (cx + r * K, cy + r), (cx, cy + r)),
            ('C', (cx - r * K, cy + r), (cx - r, cy + r * K), (cx - r, cy)),
            ('C', (cx - r, cy - 0.8 * r), (cx - r * 0.4, cy - 1.4 * r), (cx, cy - 2.4 * r))]

def rain():
    return [(BLACK, S(*cloud_shape(-14))), (60, S(drop(30, 82, 5), drop(50, 90, 5), drop(70, 82, 5)))]

def snowflake():
    out = []
    for d in range(0, 360, 60):
        out += [turn(c, d) for c in stroke([(50, 50), (50, 6)], 6) + stroke([(38, 14), (50, 24), (62, 14)], 5) + stroke([(40, 28), (50, 36), (60, 28)], 4)]
    return [(BLACK, S(*out))]

def lightning():
    return [(BLACK, S(poly([(56, 2), (20, 54), (46, 54), (36, 98), (80, 38), (54, 38), (70, 2)])))]

def umbrella():
    top = [('M', (4, 52))] + arc_segs(50, 52, 46, 180, 360)
    for i in range(4):
        x0 = 96 - i * 23
        top += arc_segs(x0 - 11.5, 52, 11.5, 0, -180)
    return [(BLACK, S(top) + stroke([(50, 50), (50, 82)] + arc_pts(41, 82, 9, 0, 180)[1:], 6))]

def thermometer():
    return [(BLACK, S(rrect(38, 4, 24, 70, 12), circle(50, 78, 18)) + H(rrect(44, 10, 12, 62, 6), circle(50, 78, 12))
             + S(rrect(46.5, 36, 7, 40, 3.5), circle(50, 78, 8)))]

def rainbow():
    out = []
    for i, g in enumerate((BLACK, 70, 45, 22)):
        ro = 48 - i * 9
        out.append((g, S(band(50, 80, ro, ro - 9, 180, 360))))
    return out

def pine():
    tiers = [poly([(50, 4), (74, 34), (26, 34)]), poly([(50, 20), (82, 56), (18, 56)]), poly([(50, 38), (92, 80), (8, 80)])]
    return [(BLACK, S(*tiers, rect(43, 78, 14, 18)))]

def tree():
    crown = [circle(50, 30, 24), circle(30, 44, 20), circle(70, 44, 20), circle(50, 52, 22)]
    return [(BLACK, S(*crown, poly([(44, 60), (56, 60), (58, 96), (42, 96)])))]

def leaf():
    l = [('M', (14, 86)), ('C', (10, 40), (40, 10), (90, 10)), ('C', (90, 60), (60, 90), (14, 86))]
    return [(BLACK, S(l) + H(*[hole(c) for c in stroke([(22, 78), (72, 28)], 3, ends=False)]))]

def flower():
    petals = [turn(ellipse(50, 22, 11, 18), d, 50, 40) for d in range(0, 360, 60)]
    return [(BLACK, S(*stroke([(50, 52), (50, 96)], 5), turn(ellipse(64, 78, 10, 5), -30, 64, 78))), (50, S(*petals)), (BLACK, S(circle(50, 40, 10)))]

def mountain():
    return [(BLACK, S(poly([(2, 90), (40, 20), (60, 52), (72, 36), (98, 90)]))),
            (0, S(poly([(40, 20), (50.5, 39.5), (44, 36), (38, 42), (32, 34.5)]), poly([(72, 36), (79.5, 47), (74, 45), (68, 49), (66.5, 44)])))]

def fish():
    body = [('M', (12, 50)), ('C', (24, 26), (60, 20), (78, 50)), ('C', (60, 80), (24, 74), (12, 50))]
    tail = poly([(72, 50), (96, 28), (90, 50), (96, 72)])
    return [(BLACK, S(body, tail) + H(circle(28, 46, 4)))]

def bird():
    w = [('M', (4, 44)), ('C', (16, 30), (36, 30), (50, 48)), ('C', (64, 30), (84, 30), (96, 44)),
         ('C', (82, 38), (64, 42), (50, 60)), ('C', (36, 42), (18, 38), (4, 44))]
    return [(BLACK, S(w))]

def paw():
    toes = [ellipse(24, 40, 9, 12), ellipse(42, 24, 9, 12), ellipse(60, 24, 9, 12), ellipse(78, 40, 9, 12)]
    pad = [('M', (51, 48)), ('C', (64, 48), (82, 66), (78, 80)), ('C', (74, 92), (60, 86), (51, 86)),
           ('C', (42, 86), (28, 92), (24, 80)), ('C', (20, 66), (38, 48), (51, 48))]
    return [(BLACK, S(*toes, pad))]

def xmas_tree():
    t = pine()
    balls = [circle(40, 30, 3.5), circle(58, 48, 3.5), circle(36, 64, 3.5), circle(64, 70, 3.5), circle(50, 56, 3)]
    return [(BLACK, t[0][1][:3] + H(*balls) + S(rect(43, 78, 14, 18))), (60, S(star(50, 8, 9, 4, 5)))]

def gift():
    box = S(rect(12, 44, 76, 50), rect(6, 30, 88, 16))
    ribbon_ = H(rect(45, 30, 10, 64))
    bow = S(turn(ellipse(36, 22, 14, 7), 20, 36, 22), turn(ellipse(64, 22, 14, 7), -20, 64, 22)) + H(turn(ellipse(36, 22, 7, 3), 20, 36, 22), turn(ellipse(64, 22, 7, 3), -20, 64, 22))
    return [(BLACK, box + ribbon_ + bow + S(circle(50, 26, 5)))]

def candle():
    flame = drop(50, 26, 8)
    return [(BLACK, S(rect(38, 40, 24, 56), rect(49, 30, 2, 12))), (40, S(flame))]

def bell():
    b = [('M', (50, 8)), ('C', (70, 8), (76, 26), (76, 42)), ('C', (76, 62), (82, 70), (92, 78)),
         ('L', (8, 78)), ('C', (18, 70), (24, 62), (24, 42)), ('C', (24, 26), (30, 8), (50, 8))]
    return [(BLACK, S(b, circle(50, 86, 8), circle(50, 8, 5)))]

def snowman():
    body = S(circle(50, 72, 24), circle(50, 38, 17))
    holes = H(circle(44, 34, 2.5), circle(56, 34, 2.5), circle(50, 62, 2.5), circle(50, 74, 2.5), circle(50, 86, 2.5))
    hat = S(rect(36, 20, 28, 4), rect(40, 2, 20, 19))
    return [(BLACK, body + holes + hat)]

def bauble():
    return [(BLACK, S(circle(50, 58, 38)) + H(rect(10, 44, 80, 6), rect(10, 64, 80, 6)) + S(rect(42, 14, 16, 10)) + S(circle(50, 8, 6)) + H(circle(50, 8, 3)))]

def balloon():
    b = [('M', (50, 4)), ('C', (72, 4), (86, 20), (86, 38)), ('C', (86, 60), (64, 76), (50, 78)),
         ('C', (36, 76), (14, 60), (14, 38)), ('C', (14, 20), (28, 4), (50, 4))]
    return [(BLACK, S(b, poly([(50, 76), (56, 84), (44, 84)])) + H(turn(ellipse(34, 28, 4, 9), 30, 34, 28))),
            (BLACK, stroke([(50, 84), (46, 90), (54, 94), (50, 99)], 1.5))]

def cake():
    out = S(rrect(10, 52, 80, 22, 4), rrect(6, 72, 88, 22, 4)) + H(rect(6, 80, 88, 3), rect(10, 60, 80, 3))
    for x in (30, 50, 70):
        out += S(rect(x - 3, 36, 6, 16))
    return [(BLACK, out), (40, S(*[drop(x, 26, 4) for x in (30, 50, 70)]))]

def sparkle():
    s = [('M', (50, 2)), ('C', (54, 34), (66, 46), (98, 50)), ('C', (66, 54), (54, 66), (50, 98)),
         ('C', (46, 66), (34, 54), (2, 50)), ('C', (34, 46), (46, 34), (50, 2))]
    return [(BLACK, S(s, scale(s, 0.3, 84, 16)))]

def note():
    return [(BLACK, S(turn(ellipse(34, 78, 15, 10), -20, 34, 78), rect(44, 10, 6, 68)) + S([('M', (44, 10)), ('C', (56, 22), (78, 26), (72, 52)), ('C', (70, 36), (58, 30), (50, 30)), ('L', (44, 30))]))]

def notes():
    return [(BLACK, S(turn(ellipse(24, 78, 13, 9), -20, 24, 78), turn(ellipse(72, 70, 13, 9), -20, 72, 70),
                      rect(32, 18, 6, 60), rect(80, 10, 6, 60), poly([(32, 18), (86, 10), (86, 22), (32, 30)])))]

def speaker():
    return [(BLACK, S(poly([(8, 36), (28, 36), (50, 14), (50, 86), (28, 64), (8, 64)])) + S(band(50, 50, 20, 14, -45, 45), band(50, 50, 34, 28, -50, 50), band(50, 50, 48, 42, -55, 55)))]

def headphones():
    return [(BLACK, S(band(50, 56, 42, 34, 180, 360), rrect(6, 52, 20, 36, 8), rrect(74, 52, 20, 36, 8)))]

# ── Transport ──

def wheels(*cs, r=10, hub=4):
    return [(BLACK, S(*[circle(x, y, r) for x, y in cs])), (0, S(*[circle(x, y, hub) for x, y in cs]))]

def car():
    body = rrect(8, 44, 84, 26, 8)
    cabin = poly([(24, 46), (34, 26), (66, 26), (80, 46)])
    return [(BLACK, S(body, cabin) + H(poly([(31, 42), (38, 30), (48, 30), (48, 42)]), poly([(52, 42), (52, 30), (63, 30), (72, 42)])))] + \
        wheels((28, 72), (72, 72))

def bus():
    windows = [rect(x, 30, 15, 16) for x in (14, 33, 52, 71)]
    return [(BLACK, S(rrect(8, 20, 84, 54, 8)) + H(*windows) + H(rect(14, 54, 72, 3)))] + wheels((26, 76), (74, 76), r=9)

def bicycle():
    rings = S(circle(24, 64, 18), circle(76, 64, 18)) + H(circle(24, 64, 14), circle(76, 64, 14))
    frame = stroke([(24, 64), (48, 64), (68, 38)], 4) + stroke([(24, 64), (40, 38), (48, 64)], 4) + \
        stroke([(40, 38), (68, 38)], 4) + stroke([(68, 38), (76, 64)], 4) + stroke([(34, 32), (46, 32)], 5) + stroke([(64, 28), (68, 38)], 4) + \
        stroke([(60, 28), (72, 28)], 4)
    return [(BLACK, rings), (BLACK, frame)]

def train():
    body = S(rrect(8, 38, 56, 28, 6), rect(58, 20, 30, 46), rect(54, 14, 38, 7), rect(16, 22, 11, 18), rect(4, 60, 90, 8))
    return [(BLACK, body + H(rect(64, 27, 18, 13)))] + wheels((22, 76), (44, 76), r=9) + wheels((74, 74), r=12, hub=5)

def airplane():
    body = S(rrect(44, 4, 12, 90, 6), poly([(50, 34), (94, 58), (94, 66), (50, 56), (6, 66), (6, 58)]),
             poly([(50, 78), (70, 90), (70, 96), (50, 90), (30, 96), (30, 90)]))
    return [(BLACK, [turn(c, 45) for c in body])]

def ship():
    hull = poly([(4, 58), (96, 58), (82, 84), (18, 84)])
    return [(BLACK, S(hull, rect(28, 42, 40, 18), rect(50, 22, 11, 22), rect(70, 46, 4, 12)) +
             H(*[circle(x, 70, 3.5) for x in (30, 44, 58, 72)]))]

def rocket():
    body = [('M', (50, 4)), ('C', (66, 18), (68, 44), (64, 74)), ('L', (36, 74)), ('C', (32, 44), (34, 18), (50, 4))]
    fins = S(poly([(37, 50), (20, 78), (22, 86), (38, 72)]), mirror(poly([(37, 50), (20, 78), (22, 86), (38, 72)])))
    return [(50, S(poly([(40, 74), (50, 97), (60, 74)]))), (BLACK, S(body) + fins + H(circle(50, 36, 7)))]

# ── Home ──

def house():
    walls = poly([(6, 50), (50, 12), (94, 50), (84, 50), (84, 90), (16, 90), (16, 50)])
    return [(BLACK, S(walls, rect(66, 16, 10, 22)) + H(rect(43, 62, 15, 27), rect(23, 58, 13, 12), rect(65, 58, 13, 12)))]

def key():
    return [(BLACK, S(circle(26, 50, 20), rect(42, 45, 52, 10), rect(76, 54, 6, 14), rect(86, 54, 7, 18)) + H(circle(26, 50, 9)))]

def lamp():
    return [(BLACK, S(poly([(32, 12), (68, 12), (84, 50), (16, 50)]), rect(47, 49, 6, 32), rrect(26, 80, 48, 10, 4)))]

def cup():
    body = poly([(18, 32), (74, 32), (68, 80), (24, 80)])
    steam = stroke([(36, 24), (32, 18), (36, 12), (32, 6)], 3) + stroke([(54, 24), (50, 18), (54, 12), (50, 6)], 3)
    return [(60, steam), (BLACK, S(body, band(72, 50, 16, 9, -80, 80), rrect(8, 82, 84, 8, 4)))]

def telephone():
    return [(BLACK, S(rrect(16, 46, 68, 42, 10), band(50, 58, 40, 30, 200, 340), rrect(6, 36, 24, 14, 6), rrect(70, 36, 24, 14, 6)) +
             H(circle(50, 67, 13)) + S(circle(50, 67, 6)))]

# ── Food ──

def apple():
    leaf = turn(ellipse(66, 20, 13, 6), -30, 66, 20)
    return [(BLACK, S(circle(37, 60, 27), circle(63, 60, 27), bar((50, 36), (53, 14), 5), leaf))]

def pear():
    return [(BLACK, S(circle(50, 68, 25), circle(50, 40, 15), poly([(36, 46), (64, 46), (74, 66), (26, 66)]), bar((50, 26), (54, 8), 5),
                     turn(ellipse(64, 16, 10, 5), -25, 64, 16)))]

def cherries():
    return [(BLACK, S(circle(30, 72, 15), circle(70, 74, 15)) + stroke([(30, 58), (40, 34), (54, 16)], 3) +
             stroke([(70, 60), (62, 34), (54, 16)], 3) + S(turn(ellipse(68, 18, 13, 6), 20, 68, 18)))]

def carrot():
    root = [('M', (24, 32)), ('L', (44, 24)), ('C', (60, 50), (76, 74), (86, 92)), ('C', (64, 82), (40, 62), (24, 32))]
    tops = stroke([(32, 26), (22, 8)], 5) + stroke([(34, 26), (36, 6)], 5) + stroke([(30, 28), (10, 16)], 5)
    return [(60, tops), (BLACK, S(root) + H(bar((40, 42), (50, 38), 2.5), bar((52, 60), (60, 56), 2.5)))]

def cutlery():
    fork = S(rect(17, 8, 4, 26), rect(24, 8, 4, 26), rect(31, 8, 4, 26), rrect(17, 28, 18, 14, 5), rrect(23, 38, 6, 54, 3))
    knife = S(poly([(64, 56), (64, 8), (72, 8), (80, 22), (80, 56)]), rrect(65, 54, 14, 38, 5))
    return [(BLACK, fork + knife)]

def ice_cream():
    return [(55, S(poly([(32, 46), (68, 46), (50, 96)]))), (BLACK, S(circle(50, 32, 20), circle(36, 42, 10), circle(64, 42, 10)))]

# ── People ──

def person_parts():
    return [circle(50, 16, 11), rrect(32, 31, 36, 36, 9), rrect(18, 33, 11, 32, 5.5), rrect(71, 33, 11, 32, 5.5),
            rrect(34, 62, 13, 34, 6), rrect(53, 62, 13, 34, 6)]

def person():
    return [(BLACK, S(*person_parts()))]

def woman():
    return [(BLACK, S(circle(50, 16, 11), poly([(39, 31), (61, 31), (76, 72), (24, 72)]), rrect(19, 32, 10, 30, 5),
                     rrect(71, 32, 10, 30, 5), rrect(38, 68, 9, 28, 4), rrect(53, 68, 9, 28, 4)))]

def people():
    left = [move(scale(c, 0.78, 50, 96), -18, 0) for c in person_parts()]
    right = [move(scale(c, 0.78, 50, 96), 18, 0) for c in person_parts()]
    return [(55, S(*left)), (BLACK, S(*right))]

def smiley():
    return [(BLACK, S(circle(50, 50, 45)) + H(circle(35, 38, 6), circle(65, 38, 6), band(50, 52, 28, 20, 20, 160)))]

# ── Sport ──

def ball():
    patches = [regular(50, 50, 13, 5)] + [regular(*at(50, 50, 36, -90 + 36 + 72 * i), 9, 5, turn=-90 + 36 + 72 * i + 180) for i in range(5)]
    seams = []
    for i in range(5):
        seams += stroke([at(50, 50, 13, -90 + 72 * i), at(50, 50, 27, -90 + 72 * i)], 2.5)
    return [(BLACK, S(circle(50, 50, 45))), (0, S(circle(50, 50, 41))), (BLACK, S(*patches) + seams)]

def trophy():
    cupc = S(rect(28, 10, 44, 22), ellipse(50, 30, 22, 26), band(28, 30, 15, 8, 90, 270), band(72, 30, 15, 8, -90, 90),
             rect(46, 52, 8, 18), rrect(32, 68, 36, 8, 3), rrect(26, 76, 48, 12, 3))
    return [(BLACK, cupc)]

def medal():
    straps = S(poly([(26, 4), (42, 4), (58, 44), (44, 46)]), mirror(poly([(26, 4), (42, 4), (58, 44), (44, 46)])))
    return [(60, straps), (BLACK, S(circle(50, 66, 26)) + H(star(50, 67, 15, 6.5, 5)))]

def flag():
    squares = [rect(24 + i * 7.25, 14 + j * 9, 7.25, 9) for i in range(8) for j in range(4) if (i + j) % 2 == 0]
    return [(BLACK, S(rect(14, 6, 7, 88), rect(21, 11, 64, 42))), (0, S(rect(24, 14, 58, 36))), (BLACK, S(*squares))]

def dumbbell():
    return [(BLACK, S(rect(20, 45, 60, 10), rrect(8, 28, 10, 44, 3), rrect(19, 34, 8, 32, 3), rrect(82, 28, 10, 44, 3), rrect(73, 34, 8, 32, 3)))]

CATEGORIES = [
    ("Arrows", [("right", arrow_right), ("left", turned(arrow_right, 180)), ("up", turned(arrow_right, -90)),
                ("down", turned(arrow_right, 90)), ("both ways", arrow_both), ("round", arrow_round),
                ("bent", arrow_bent), ("chevrons", chevrons), ("in a circle", arrow_in_circle), ("four ways", arrows_four)]),
    ("Shapes", [("star", star5), ("heart", heart), ("diamond", diamond), ("hexagon", hexagon), ("burst", burst),
                ("speech", speech), ("thought", thought), ("ring", ring), ("ribbon", ribbon)]),
    ("Signs", [("warning", warning), ("info", info), ("check", check), ("cross", cross), ("no entry", no_entry),
               ("question", question), ("plus", plus), ("forbidden", forbidden)]),
    ("Office", [("envelope", envelope), ("pencil", pencil), ("scissors", scissors), ("paper clip", paperclip),
                ("book", book), ("clock", clock), ("light bulb", bulb), ("magnifier", magnifier), ("calendar", calendar)]),
    ("Weather", [("sun", sun), ("moon", moon), ("cloud", cloud), ("rain", rain), ("snowflake", snowflake),
                 ("lightning", lightning), ("umbrella", umbrella), ("thermometer", thermometer), ("rainbow", rainbow)]),
    ("Nature", [("pine", pine), ("tree", tree), ("leaf", leaf), ("flower", flower), ("mountain", mountain),
                ("fish", fish), ("bird", bird), ("paw", paw)]),
    ("Festive", [("christmas tree", xmas_tree), ("gift", gift), ("candle", candle), ("bell", bell), ("snowman", snowman),
                 ("bauble", bauble), ("balloon", balloon), ("cake", cake), ("sparkle", sparkle)]),
    ("Music", [("note", note), ("notes", notes), ("speaker", speaker), ("headphones", headphones)]),
    ("Transport", [("car", car), ("bus", bus), ("bicycle", bicycle), ("train", train), ("airplane", airplane),
                   ("ship", ship), ("rocket", rocket)]),
    ("Home", [("house", house), ("key", key), ("lamp", lamp), ("cup", cup), ("telephone", telephone)]),
    ("Food", [("apple", apple), ("pear", pear), ("cherries", cherries), ("carrot", carrot), ("knife and fork", cutlery),
              ("ice cream", ice_cream)]),
    ("People", [("person", person), ("woman", woman), ("people", people), ("smiley", smiley)]),
    ("Sport", [("ball", ball), ("trophy", trophy), ("medal", medal), ("finish flag", flag), ("dumbbell", dumbbell)]),
]

# ── Writing them ──

def cvg(records, w=1000, h=1000, canvas=100):
    def P(p):
        return (p[0] / canvas * 16384, p[1] / canvas * 16384)
    out = bytearray(b"CALAMUSCVG") + struct.pack(">HHIHH", 1000, 3, 0, w, h)
    for grey, contours in records:
        if not contours:
            continue
        pts = [P(p) for c in contours for s in c for p in s[1:]]
        x0 = max(0, min(p[0] for p in pts)); y0 = max(0, min(p[1] for p in pts))
        x1 = min(16384, max(p[0] for p in pts)); y1 = min(16384, max(p[1] for p in pts))
        bx, by = int(x0), int(y0)
        bw, bh = max(1, math.ceil(x1) - bx), max(1, math.ceil(y1) - by)
        def Q(p):
            p = P(p)
            return (max(0, min(16384, round((p[0] - bx) * 16384 / bw))), max(0, min(16384, round((p[1] - by) * 16384 / bh))))
        cmds = bytearray()
        for c in contours:
            for s in c:
                if s[0] == 'M':
                    cmds += struct.pack(">HHH", 0, *Q(s[1]))
                elif s[0] == 'L':
                    cmds += struct.pack(">HHH", 1, *Q(s[1]))
                else:
                    cmds += struct.pack(">H", 2) + b"".join(struct.pack(">HH", *Q(p)) for p in s[1:])
            cmds += struct.pack(">HHH", 1, *Q(c[0][1]))            # each contour closed where it began
        cmds += struct.pack(">H", 15)
        rec = struct.pack(">HHHHHHHHH", bx, by, bw, bh, 1, grey, 0, 0, 0) + struct.pack(">H", 0) + cmds
        out += struct.pack(">HI", 4, 6 + len(rec)) + rec
    struct.pack_into(">I", out, 14, len(out) - 22)
    return bytes(out)

def main():
    root = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "HD", "system", "symbols"))
    made = []
    for cat, syms in CATEGORIES:
        d = os.path.join(root, cat)
        os.makedirs(d, exist_ok=True)
        for name, f in syms:
            path = os.path.join(d, name + ".cvg")
            open(path, "wb").write(cvg(f()))
            made.append(path)
    print(f"{len(made)} symbols in {len(CATEGORIES)} categories in {root}")
    if len(sys.argv) > 1 and sys.argv[1] == "sheet":
        only = sys.argv[2:]
        sheet(root, os.path.join(os.getcwd(), "symbols.png"), only, 256 if only else 96, len(only) if only else 10)

# ── A sheet of them all (to look at; the same reading Folio does: non-zero, the records in order) ──

def render(data, size):
    w, h = struct.unpack(">HH", data[18:22])
    img = [[255] * size for _ in range(size)]
    p = 22
    while p + 6 <= len(data):
        t, l = struct.unpack(">HI", data[p:p + 6])
        r = data[p + 6:p + l]
        bx, by, bw, bh, ff, fa = struct.unpack(">HHHHHH", r[:12])
        q = 20; subs = []; cur = None
        def pt():
            nonlocal q
            x, y = struct.unpack(">HH", r[q:q + 2 * 2]); q += 4
            return ((bx + x * bw / 16384) / 16384 * size, (by + y * bh / 16384) / 16384 * size)
        while q + 2 <= len(r):
            c = struct.unpack(">H", r[q:q + 2])[0]; q += 2
            if c == 0: cur = [pt()]; subs.append(cur)
            elif c == 1: cur.append(pt())
            elif c == 2:
                a, b, e = pt(), pt(), pt(); p0 = cur[-1]
                for i in range(1, 9):
                    t_ = i / 8; u = 1 - t_
                    cur.append((u ** 3 * p0[0] + 3 * u * u * t_ * a[0] + 3 * u * t_ * t_ * b[0] + t_ ** 3 * e[0],
                                u ** 3 * p0[1] + 3 * u * u * t_ * a[1] + 3 * u * t_ * t_ * b[1] + t_ ** 3 * e[1]))
            else: break
        edges = []
        for s in subs:
            for i in range(len(s)):
                a, b = s[i], s[(i + 1) % len(s)]
                if a[1] != b[1]:
                    edges.append((a, b, 1 if b[1] > a[1] else -1))
        col = 255 - fa * 255 // 100
        for y in range(size):
            yy = y + 0.5
            xs = []
            for a, b, d in edges:
                if (a[1] <= yy < b[1]) or (b[1] <= yy < a[1]):
                    xs.append((a[0] + (yy - a[1]) * (b[0] - a[0]) / (b[1] - a[1]), d))
            xs.sort()
            wind = 0
            for i in range(len(xs) - 1):
                wind += xs[i][1]
                if wind != 0:
                    for x in range(max(0, int(xs[i][0] + 0.5)), min(size, int(xs[i + 1][0] + 0.5))):
                        img[y][x] = col
        p += l
    return img

def sheet(root, out, only=None, cell=96, cols=10):
    items = []
    for cat, syms in CATEGORIES:
        items += [os.path.join(root, cat, n + ".cvg") for n, _ in syms if not only or n in only]
        items += [None] * (-len(items) % cols)
    items = [i for k, i in enumerate(items) if not only or i or k % cols < len(only)]
    rows = len(items) // cols
    W, Hh = cols * cell, rows * cell
    px = bytearray([255]) * (W * Hh)
    for i, path in enumerate(items):
        if not path:
            continue
        img = render(open(path, "rb").read(), cell - 16)
        ox, oy = (i % cols) * cell + 8, (i // cols) * cell + 8
        for y, row in enumerate(img):
            for x, v in enumerate(row):
                px[(oy + y) * W + ox + x] = v
    raw = b"".join(b"\0" + bytes(px[y * W:(y + 1) * W]) for y in range(Hh))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    open(out, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, Hh, 8, 0, 0, 0, 0)) +
                          chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    print(out)

if __name__ == "__main__":
    main()
