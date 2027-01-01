# Makes the data of the Orbs demo: python3 tools/assets/examples/asm/orbs/make_data.py
#   tables.i    a sine, the depths' scales, the swell, the sky, the colours, each ball's colour
#   balls.bin   the balls: eight colours, each 64 × 64 and 32 × 32
#   shapes.bin  six shapes of 1,440 points, in 64ths
import math, colorsys, os, struct

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'orbs')

N, HUES, LEVELS, FIRST = 1440, 8, 14, 16
DEPTH, SCALE = 640, 1.25                    # the eye's distance, and how large a point in the middle is shown
out = ["; Made by tools/assets/examples/asm/orbs/make_data.py.", ""]

out.append("; A turn in 1024 steps, -32767 to 32767")
out.append("sine:")
for i in range(0, 1024, 16):
    out.append("        dc.w    " + ",".join(str(round(32767 * math.sin(2 * math.pi * k / 1024))) for k in range(i, i + 16)))

out.append("")
out.append("; How large a thing at the depth z is shown, in 256ths, for z from -256 to 255: `scales` is z = 0")
out.append("scales_far:")
vals = [round(SCALE * DEPTH * 256 / (DEPTH + z)) for z in range(-256, 256)]
for i in range(0, 512, 16):
    if i == 256: out.append("scales:")
    out.append("        dc.w    " + ",".join(map(str, vals[i:i + 16])))

out.append("")
out.append("; The swell: how much larger or smaller a ball is, in 256ths, round a wave of 256 steps")
out.append("swell:")
vals = [round(256 * (1 + 0.30 * math.sin(2 * math.pi * k / 256))) for k in range(256)]
for i in range(0, 256, 16):
    out.append("        dc.w    " + ",".join(map(str, vals[i:i + 16])))

out.append("")
out.append("; The sky behind the balls, a colour a line ($AARRGGBB): night at the top, a glow low down")
out.append("sky:")
rows = []
for y in range(720):
    t = y / 719
    glow = math.exp(-((t - 0.86) / 0.16) ** 2)
    rows.append("$FF%02X%02X%02X" % (round(4 + 10 * t + 70 * glow), round(5 + 8 * t + 18 * glow), round(16 + 34 * t + 50 * glow)))
for i in range(0, 720, 8):
    out.append("        dc.l    " + ",".join(rows[i:i + 8]))

out.append("")
out.append("; The balls' colours: for each of the eight, fourteen shades from its dark edge to its highlight")
out.append("colours:")
for h in range(HUES):
    row = []
    for l in range(LEVELS):
        t = l / (LEVELS - 1)
        r, g, b = colorsys.hsv_to_rgb(h / HUES, min(1.0, 0.95 - 0.85 * max(0.0, t - 0.6) / 0.4), 0.14 + 0.86 * min(1.0, t / 0.75))
        row.append("$FF%02X%02X%02X" % (round(r * 255), round(g * 255), round(b * 255)))
    out.append("        dc.l    " + ",".join(row))

out.append("")
out.append("; Each ball's colour, 0-7: eight bands through the shape")
out.append("hues:")
vals = [i * HUES // N for i in range(N)]
for i in range(0, N, 32):
    out.append("        dc.b    " + ",".join(map(str, vals[i:i + 32])))
out.append("        even")
open(os.path.join(OUT, "tables.i"), "w").write("\n".join(out) + "\n")

# The balls: lit from the upper left, 0 see-through
def ball(size, hue):
    px, r = bytearray(), size / 2
    for y in range(size):
        for x in range(size):
            dx, dy = (x + 0.5 - r) / r, (y + 0.5 - r) / r
            d2 = dx * dx + dy * dy
            if d2 > 0.97:
                px.append(0)
                continue
            dz = math.sqrt(max(0.0, 1 - d2))
            lamp = max(0.0, -dx * 0.50 - dy * 0.58 + dz * 0.64)           # towards the lamp
            shine = max(0.0, -dx * 0.36 - dy * 0.42 + dz * 0.83) ** 40    # and its reflection
            light = min(1.0, 0.10 + 0.62 * lamp + 0.55 * shine) * (0.55 + 0.45 * min(1.0, (1 - d2) * 6))
            px.append(FIRST + hue * LEVELS + min(LEVELS - 1, int(light * LEVELS)))
    return px
data = bytearray()
for h in range(HUES):
    data += ball(64, h) + ball(32, h)
open(os.path.join(OUT, "balls.bin"), "wb").write(data)

# The shapes: 1,440 points each, no further than 200 from the middle, written in 64ths
def lattice():
    return [((x - 5.5) * 21, (y - 4.5) * 25, (z - 5.5) * 21) for y in range(10) for z in range(12) for x in range(12)]
def sphere():
    pts = []
    for i in range(N):
        y = 1 - 2 * (i + 0.5) / N
        r, a = math.sqrt(1 - y * y), i * math.pi * (3 - math.sqrt(5))
        pts.append((190 * r * math.cos(a), -190 * y, 190 * r * math.sin(a)))
    return pts
def torus():
    pts = []
    for i in range(48):
        for j in range(30):
            a, b = 2 * math.pi * i / 48, 2 * math.pi * j / 30
            pts.append(((135 + 60 * math.cos(b)) * math.cos(a), 60 * math.sin(b), (135 + 60 * math.cos(b)) * math.sin(a)))
    return pts
def sheet():
    pts = []
    for j in range(30):
        for i in range(48):
            x, z = (i - 23.5) * 6.6, (j - 14.5) * 7.5
            pts.append((x, 34 * math.sin(x / 38) * math.cos(z / 30), z))
    return pts
def helix():
    pts = []
    for i in range(N // 3):
        t = i / (N // 3 - 1)
        for s in range(3):
            a = t * 6 * math.pi + s * 2 * math.pi / 3
            pts.append((80 * math.cos(a), (t - 0.5) * 360, 80 * math.sin(a)))
    return pts
def knot():
    def at(t): return ((math.sin(t) + 2 * math.sin(2 * t)) * 52, (math.cos(t) - 2 * math.cos(2 * t)) * 52, -math.sin(3 * t) * 52)
    pts = []
    for i in range(144):
        t = 2 * math.pi * i / 144
        p, q = at(t), at(t + 0.01)
        tx, ty, tz = (q[0] - p[0], q[1] - p[1], q[2] - p[2])
        l = math.sqrt(tx * tx + ty * ty + tz * tz); tx, ty, tz = tx / l, ty / l, tz / l
        ux, uy, uz = ty * 1 - tz * 0.3, tz * 0.2 - tx * 1, tx * 0.3 - ty * 0.2             # across the curve
        l = math.sqrt(ux * ux + uy * uy + uz * uz); ux, uy, uz = ux / l, uy / l, uz / l
        vx, vy, vz = ty * uz - tz * uy, tz * ux - tx * uz, tx * uy - ty * ux
        for j in range(10):
            b = 2 * math.pi * j / 10
            c, s = 26 * math.cos(b), 26 * math.sin(b)
            pts.append((p[0] + c * ux + s * vx, p[1] + c * uy + s * vy, p[2] + c * uz + s * vz))
    return pts
shapes = bytearray()
for make in (lattice, sphere, torus, helix, knot, sheet):
    pts = make()
    assert len(pts) == N, (make.__name__, len(pts))
    far = max(math.sqrt(x * x + y * y + z * z) for x, y, z in pts)
    assert far <= 201, (make.__name__, far)
    for p in pts: shapes += struct.pack(">3h", *(round(c * 64) for c in p))
open(os.path.join(OUT, "shapes.bin"), "wb").write(shapes)
print(len(data), "bytes of balls,", len(shapes), "of shapes")
