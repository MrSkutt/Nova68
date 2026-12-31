#!/usr/bin/env python3
"""Makes the objects Solid shows, as meshes (what is in them is told in HD/system/mesh.s):

    python3 tools/assets/examples/models/make_models.py

writes HD/examples/models: ship.n68m, goblet.n68m, rings.n68m (Nova's own format) and castle.3D2 (the
Atari ST's CAD-3D 2.0's), and HD/system/apps/solid_stone.n68m, the stone Solid shows without a file.

x is to the right, y away and z up, in hundredths; CAD-3D's room is 90 wide (-45 to 45). A face's
corners go against the clock seen from outside."""
import math
import os
import struct
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..")


class Part:
    """An object: points, and flat faces of three corners or more, each in a colour."""

    def __init__(self, name):
        self.name, self.points, self.faces, self.at = name, [], [], {}

    def point(self, p):
        key = tuple(int(round(c * 100)) for c in p)
        if key not in self.at:
            self.at[key] = len(self.points)
            self.points.append(key)
        return self.at[key]

    def face(self, corners, colour):
        """A face, cut in triangles from its first corner; only its own sides are lines."""
        c = []
        for p in corners:
            i = self.point(p)
            if i not in c:
                c.append(i)
        for i in range(1, len(c) - 1):
            edges = 2 | (4 if i == 1 else 0) | (1 if i == len(c) - 2 else 0)
            self.faces.append((c[0], c[i], c[i + 1], colour, edges))

    def spin(self, profile, around, colour, turn=0.0, centre=(0, 0), closed=False):
        """A profile of (radius, z), from the bottom up its outside, spun round a line upright."""
        ring = [[(centre[0] + r * math.cos(2 * math.pi * (i + turn) / around),
                  centre[1] + r * math.sin(2 * math.pi * (i + turn) / around), z) for i in range(around)]
                for r, z in profile]
        pairs = list(zip(range(len(ring) - 1), range(1, len(ring)))) + ([(len(ring) - 1, 0)] if closed else [])
        for n, (a, b) in enumerate(pairs):
            for i in range(around):
                j = (i + 1) % around
                self.face([ring[a][i], ring[a][j], ring[b][j], ring[b][i]], colour(n, i) if callable(colour) else colour)

    def loft(self, sections, colours, ends=True):
        """Sections of as many corners each, one after another; each against the clock seen from the first's end."""
        n = len(sections[0])
        for s in range(len(sections) - 1):
            a, b = sections[s], sections[s + 1]
            for i in range(n):
                j = (i + 1) % n
                self.face([a[j], a[i], b[i], b[j]], colours[i % len(colours)] if isinstance(colours, list) else colours(s, i))
        if ends:
            c = colours[0] if isinstance(colours, list) else colours(0, 0)
            self.face(sections[0], c)
            self.face(sections[-1][::-1], c)

    def box(self, x0, y0, z0, x1, y1, z1, colour):
        p = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        for f in ((0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6), (4, 5, 7, 6), (2, 3, 1, 0)):
            self.face([p[i] for i in f], colour)


def write_n68m(path, colours, parts):
    out = b"N68M" + struct.pack(">HHH", 1, len(parts), len(colours)) + bytes(22)
    out += b"".join(struct.pack(">I", c) for c in colours)
    for p in parts:
        out += p.name.encode("latin1")[:15].ljust(16, b"\0") + struct.pack(">HHI", len(p.points), len(p.faces), 0)
        out += b"".join(struct.pack(">3h", *q) for q in p.points)
        out += b"".join(struct.pack(">4H", a, b, c, e << 8 | k) for a, b, c, k, e in p.faces)
    write(path, out)


def write_3d2(path, palette, bases, parts):
    """CAD-3D 2.0's: its lamps (one, over the left shoulder, and a little light from everywhere) as it has them."""
    head = struct.pack(">2H", 0x3D02, len(parts)) + struct.pack(">3H", 1, 0, 0) + struct.pack(">4H", 7, 0, 0, 2)
    head += struct.pack(">3h", 30, 0, 0) + struct.pack(">3h", -40, 0, 0) + struct.pack(">3h", -30, 0, 0)
    head += struct.pack(">16H", *palette) + struct.pack(">16H", *bases) + struct.pack(">3H", 2, 15, 1)
    out = head.ljust(256, b"\0")
    for p in parts:
        out += p.name.encode("latin1")[:8].ljust(9, b"\0") + struct.pack(">H", len(p.points))
        out += b"".join(struct.pack(">3h", *q) for q in p.points) + struct.pack(">H", len(p.faces))
        out += b"".join(struct.pack(">4H", a, b, c, e << 8 | k) for a, b, c, k, e in p.faces)
    write(path, out)


def write(path, data):
    path = os.path.normpath(os.path.join(OUT or ROOT, os.path.basename(path) if OUT else path))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    print(f"{os.path.basename(path)}: {len(data)} bytes")


def stone():
    """A stone cut like Nova's sign: a table, a crown and a point, in the colours of the sign."""
    colours = [0xFFF0C8, 0xFFC85A, 0xFF9650, 0xFA6EA0, 0xE65AC8, 0xAA6EFA, 0x7850E6]
    p, n = Part("Stone"), 8
    def ring(r, z, turn): return [(r * math.cos(2 * math.pi * (i + turn) / n), r * math.sin(2 * math.pi * (i + turn) / n), z) for i in range(n)]
    table, crown, girdle, low = ring(15, 15, 0.5), ring(23, 9.5, 0), ring(29, 2.5, 0.5), ring(29, 0.5, 0.5)
    pavilion, tip = ring(14, -17, 0), (0, 0, -32)
    p.face(table, 0)
    for i in range(n):
        j = (i + 1) % n
        p.face([table[i], crown[j], table[j]], 1)
        p.face([crown[i], girdle[i], table[i]], 2)
        p.face([crown[j], table[i], girdle[i]], 1)
        p.face([girdle[i], girdle[j], crown[j]], 2)
        p.face([girdle[i], low[i], low[j], girdle[j]], 3)
        p.face([low[i], pavilion[j], low[j]], 4)
        p.face([low[i], pavilion[i], pavilion[j]], 5)
        p.face([pavilion[i], tip, pavilion[j]], 6)
    # (the crown's triangles meet at the table's corners: one of the two at each is enough)
    write_n68m("HD/system/apps/solid_stone.n68m", colours, [fix(p)])


def fix(p):
    """The same triangle twice (either way round) taken out, and each turned to look away from the middle."""
    seen, faces = set(), []
    mid = [sum(q[i] for q in p.points) / len(p.points) for i in range(3)]
    for a, b, c, k, e in p.faces:
        key = frozenset((a, b, c))
        if key in seen:
            continue
        seen.add(key)
        A, B, C = (p.points[i] for i in (a, b, c))
        u, v = [B[i] - A[i] for i in range(3)], [C[i] - A[i] for i in range(3)]
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        if sum(n[i] * (A[i] - mid[i]) for i in range(3)) < 0:
            b, c, e = c, b, (e & 2) | (e & 4) >> 2 | (e & 1) << 2
        faces.append((a, b, c, k, e))
    p.faces = faces
    return p


def goblet():
    """A profile spun round, the outside up and the inside down again: CAD-3D's Spin."""
    colours = [0xFFC846, 0xE69628, 0xDC3C50, 0xFFE08C]
    p = Part("Goblet")
    outside = [(0, -34), (17, -34), (17.5, -32.5), (15, -31), (8, -29), (3.4, -25), (2.6, -18), (4.6, -14.5), (4.6, -12.5), (2.8, -9),
               (3.6, -4), (9, 0), (15, 6), (18.6, 14), (20, 23), (19.4, 33)]
    inside = [(18.2, 33), (18.8, 23), (17.4, 14.5), (14, 7.5), (8, 3), (0, 1.2)]
    p.spin(outside + inside, 24, lambda n, i: 1 if n in (6, 7, 8) else 2 if n in (12, 13) and i % 4 < 2 else 3 if n == 15 else 0)
    write_n68m("HD/examples/models/goblet.n68m", colours, [p])


def ring_part(name, R, r, centre, axes, colour, around=28, sides=10):
    p = Part(name)
    u, v, w = axes
    def at(i, j):
        a, b = 2 * math.pi * i / around, 2 * math.pi * j / sides
        k = R + r * math.cos(b)
        q = [centre[n] + k * math.cos(a) * u[n] + k * math.sin(a) * v[n] + r * math.sin(b) * w[n] for n in range(3)]
        return tuple(q)
    for i in range(around):
        for j in range(sides):
            p.face([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)], colour(i) if callable(colour) else colour)
    return p


def rings():
    """Three rings linked with each other: no order of drawing whole faces shows them right."""
    colours = [0xFF5050, 0xFFAA3C, 0x3CC878, 0x5AE6C8, 0x4678FF, 0x9682FF]
    x, y, z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
    parts = [ring_part("Red", 21, 4, (-13, 0, 0), (x, y, z), lambda i: i // 2 % 2),
             ring_part("Green", 21, 4, (8, 0, 0), (x, z, (0, -1, 0)), lambda i: 2 + i // 2 % 2),
             ring_part("Blue", 21, 4, (29, 0, 0), (x, y, z), lambda i: 4 + i // 2 % 2)]
    write_n68m("HD/examples/models/rings.n68m", colours, parts)


def ship():
    """A ship of several parts: a hull drawn out through its sections, wings, engines, a cockpit."""
    WHITE, GREY, RED, DARK, GLASS, FIRE, GOLD = range(7)
    colours = [0xE6EBF5, 0x9BA5BE, 0xDC3246, 0x50596E, 0x50BEFF, 0xFFB43C, 0xF0C850]
    def oval(y, w, h, z, n=10, flat=0.6):                   # (seen from the front, against the clock)
        out = []
        for i in range(n):
            a = 2 * math.pi * (i + 0.5) / n
            s = math.sin(a)
            out.append((w * math.cos(a), y, z + h * (s if s > 0 else s * flat)))
        return out
    hull = Part("Hull")
    hull.loft([oval(-42, 0.7, 0.6, -1), oval(-36, 2.6, 2.0, -0.8), oval(-26, 4.6, 3.4, -0.3), oval(-12, 6.6, 4.8, 0), oval(6, 8, 5.8, 0),
               oval(22, 7.4, 5.4, 0), oval(30, 5.6, 4.2, 0)],
              lambda s, i: RED if s == 0 else GREY if i in (5, 6, 7, 8, 9) else GOLD if s == 2 else WHITE)
    glass = Part("Cockpit")
    glass.loft([[(0.4 * math.cos(a), -25, 2.7 + 0.3 * math.sin(a)) for a in [2 * math.pi * (i + 0.5) / 8 for i in range(8)]],
                oval(-19, 2.7, 3.2, 3.4, 8, 0.4), oval(-11, 3.4, 3.8, 4.0, 8, 0.4), oval(-3, 2.6, 2.2, 5.0, 8, 0.4), oval(3, 0.5, 0.5, 5.6, 8, 0.4)], [GLASS])
    parts = [hull, glass]
    for side, name in ((-1, "Left"), (1, "Right")):
        wing = Part(name + " wing")
        def section(x, front, back, z, thick):
            c = [(side * x, front, z), (side * x, (front + back) / 2, z - thick), (side * x, back, z), (side * x, (front + back) / 2, z + thick)]
            return c if side < 0 else c[::-1]
        wing.loft([section(5, -8, 24, -0.5, 1.8), section(20, 8, 26, -1.8, 1.1), section(33, 19, 28, -3, 0.5)][::1],
                  lambda s, i: RED if s == 1 else WHITE if i in ((2, 3) if side < 0 else (0, 3)) else GREY)
        wing.faces = outward(wing)
        parts.append(wing)
        pod = Part(name + " engine")
        pod.spin([(0, -14), (1.6, -13), (3.0, -9), (3.4, 0), (3.4, 12), (2.6, 16), (2.2, 16), (1.6, 13), (0, 12)], 12,
                 lambda n, i: FIRE if n >= 6 else DARK if n in (4, 5) else GOLD if n == 2 else GREY)
        pod.points = [(int(round(side * 1300)) + x, z + 1500, y - 330) for x, y, z in pod.points]    # (laid down along the ship)
        pod.faces = [(a, c, b, k, (e & 2) | (e & 4) >> 2 | (e & 1) << 2) for a, b, c, k, e in pod.faces]
        parts.append(pod)
        fin = Part(name + " fin")
        def slab(z, front, back, x, t):
            return [(side * x - t, front, z), (side * x + t, front, z), (side * x + t, back, z), (side * x - t, back, z)]
        fin.loft([slab(-0.4, 14, 28, 20, 0.5), slab(11, 25, 32, 24, 0.25)], lambda s, i: RED)
        fin.faces = outward(fin)
        parts.append(fin)
    write_n68m("HD/examples/models/ship.n68m", colours, parts)


def outward(p):
    """The faces of a part without hollows, each turned to look away from its middle."""
    q = Part(p.name)
    q.points, q.faces = p.points, p.faces
    mid = [sum(c[i] for c in p.points) / len(p.points) for i in range(3)]
    out = []
    for a, b, c, k, e in p.faces:
        A, B, C = (p.points[i] for i in (a, b, c))
        u, v = [B[i] - A[i] for i in range(3)], [C[i] - A[i] for i in range(3)]
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        if sum(n[i] * ((A[i] + B[i] + C[i]) / 3 - mid[i]) for i in range(3)) < 0:
            b, c, e = c, b, (e & 2) | (e & 4) >> 2 | (e & 1) << 2
        out.append((a, b, c, k, e))
    return out


def castle():
    """A castle as CAD-3D would have saved it: 16 colours of 3 bits a gun, in groups of shades."""
    palette = [0x000, 0x222, 0x444, 0x555, 0x666, 0x200, 0x400, 0x620, 0x731, 0x020, 0x030, 0x140, 0x253, 0x013, 0x035, 0x357]
    bases = [0, 1, 1, 1, 1, 5, 5, 5, 5, 9, 9, 9, 9, 13, 13, 13]
    STONE, ROOF, GRASS, WATER = 3, 7, 11, 14
    parts = []
    ground = Part("GROUND")
    ground.spin([(0, -16), (44, -16), (44, -14)], 20, WATER)
    ground.spin([(44, -14), (36, -14)], 20, WATER)
    ground.spin([(36, -14), (32, -10), (0, -10)], 20, GRASS)
    parts.append(ground)
    walls = Part("WALLS")
    for x0, y0, x1, y1 in ((-20, -21, 20, -19), (-20, 19, 20, 21), (-21, -20, -19, 20), (19, -20, 21, 20)):
        walls.box(x0, y0, -10, x1, y1, 1, STONE)
        along = x1 - x0 > y1 - y0                           # its battlements
        for i in range(7):
            t = -15 + i * 5 - 1.25
            if along:
                walls.box(t, y0, 1, t + 2.5, y1, 3, STONE)
            else:
                walls.box(x0, t, 1, x1, t + 2.5, 3, STONE)
    parts.append(walls)
    for n, (x, y) in enumerate(((-20, -20), (20, -20), (20, 20), (-20, 20))):
        t = Part(f"TOWER{n + 1}")
        t.spin([(0, -10), (5, -10), (4.6, 8), (5.6, 9), (5.6, 11), (0, 11)], 10, STONE, centre=(x, y))
        t.spin([(6.4, 11), (0, 22)], 10, ROOF, centre=(x, y))
        t.spin([(0, 11), (6.4, 11)], 10, ROOF, centre=(x, y))
        parts.append(t)
    keep = Part("KEEP")
    keep.box(-8, -6, -10, 8, 10, 14, STONE)
    p = [(-9, -7, 14), (9, -7, 14), (9, 11, 14), (-9, 11, 14)]
    top = [(0, -3, 26), (0, 7, 26)]
    keep.face([p[0], p[1], top[0]], ROOF)
    keep.face([p[1], p[2], top[1], top[0]], ROOF)
    keep.face([p[2], p[3], top[1]], ROOF)
    keep.face([p[3], p[0], top[0], top[1]], ROOF)
    keep.face(p[::-1], ROOF)
    parts.append(keep)
    gate = Part("GATE")
    gate.box(-4, -22.5, -10, 4, -18.5, 4, STONE)
    gate.box(-2.4, -23, -10, 2.4, -22, -2, 6)
    parts.append(gate)
    write_3d2("HD/examples/models/castle.3D2", palette, bases, parts)


OUT = None
if __name__ == "__main__":
    OUT = sys.argv[1] if len(sys.argv) > 1 else None    # (a folder of their own, to try them)
    stone()
    goblet()
    rings()
    ship()
    castle()
