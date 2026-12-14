# Draws Nova 68's icon: "NOVA 68" in the style of the demo's font (a rainbow core in a blue
# bevel) over a night sky with copper bars, in the rounded square of a macOS icon.
#
#   python3 make_icon.py        → icon.png (1024 × 1024), icon64.rgba (for the machine's window)
#   make_icons.sh               → Nova68.icns and Nova68.ico from icon.png
import colorsys, math, random, struct, zlib

N = 1024                 # the icon
SS = 2                   # drawn at twice the size, for smooth edges
S = N * SS

# The letters, as lines on a 7 × 7 grid (from tools/assets/examples/asm/demo/make_font.py)
GLYPHS = {
    'N': [[(0, 6), (0, 0), (6, 6), (6, 0)]],
    'O': [[(1, 0), (5, 0), (6, 1), (6, 5), (5, 6), (1, 6), (0, 5), (0, 1), (1, 0)]],
    'V': [[(0, 0), (0, 3), (3, 6), (6, 3), (6, 0)]],
    'A': [[(0, 6), (0, 2), (2, 0), (4, 0), (6, 2), (6, 6)], [(0, 3.5), (6, 3.5)]],
    '6': [[(6, 0), (1, 0), (0, 1), (0, 5), (1, 6), (5, 6), (6, 5), (6, 4), (5, 3), (0, 3)]],
    '8': [[(1, 0), (5, 0), (6, 1), (6, 2), (5, 3), (1, 3), (0, 2), (0, 1), (1, 0)],
          [(1, 3), (5, 3), (6, 4), (6, 5), (5, 6), (1, 6), (0, 5), (0, 4), (1, 3)]],
}

def new_mask(): return bytearray(S * S)

def fill_convex(mask, pts):
    """Fills a convex polygon (in big-picture pixels)."""
    ys = [p[1] for p in pts]
    for y in range(max(0, int(min(ys))), min(S, int(max(ys)) + 1)):
        yc = y + 0.5
        xs = []
        for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
            if (y0 <= yc < y1) or (y1 <= yc < y0):
                xs.append(x0 + (yc - y0) * (x1 - x0) / (y1 - y0))
        if len(xs) >= 2:
            a, b = max(0, int(round(min(xs)))), min(S, int(round(max(xs))))
            if b > a: mask[y * S + a:y * S + b] = b'\x01' * (b - a)

def hull(points):
    pts = sorted(set(points))
    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(p)
        return h
    lower, upper = half(pts), half(reversed(pts))
    return lower[:-1] + upper[:-1]

def stroke(mask, a, b, r):
    """A square brush of half-size r swept from a to b."""
    corners = [(x + dx, y + dy) for (x, y) in (a, b) for dx in (-r, r) for dy in (-r, r)]
    fill_convex(mask, hull(corners))

def text(masks, word, x0, y0, ux, uy, gap, core, rim):
    """Draws a word: each letter 6 units wide; masks = (core, outer)."""
    for i, ch in enumerate(word):
        ox = x0 + i * (6 * ux + gap)
        for line in GLYPHS[ch]:
            pts = [(ox + x * ux, y0 + y * uy) for x, y in line]
            for a, b in zip(pts, pts[1:]):
                stroke(masks[0], a, b, core)
                stroke(masks[1], a, b, rim)

# The rounded square: 824 of 1024, as macOS icons are
def rounded_square(mask, inset, radius):
    for y in range(S):
        yc = y + 0.5
        top, bottom = inset + radius, S - inset - radius
        if yc < inset or yc > S - inset: continue
        dy = top - yc if yc < top else yc - bottom if yc > bottom else 0
        if dy > radius: continue
        dx = radius - math.sqrt(max(0, radius * radius - dy * dy)) if dy > 0 else 0
        a, b = int(round(inset + dx)), int(round(S - inset - dx))
        mask[y * S + a:y * S + b] = b'\x01' * (b - a)

square, core, outer = new_mask(), new_mask(), new_mask()
rounded_square(square, 100 * SS, 185 * SS)
# "68", big, and "NOVA" above it
text((core, outer), '68', 222 * SS, 395 * SS, 43 * SS, 56 * SS, 64 * SS, 27 * SS, 47 * SS)
text((core, outer), 'NOVA', 318 * SS, 222 * SS, 13 * SS, 16 * SS, 24 * SS, 9 * SS, 17 * SS)

def coverage(mask):
    out = bytearray(N * N)
    for y in range(N):
        r0, r1 = 2 * y * S, (2 * y + 1) * S
        for x in range(N):
            i = 2 * x
            out[y * N + x] = mask[r0 + i] + mask[r0 + i + 1] + mask[r1 + i] + mask[r1 + i + 1]
    return out

sq, co, ou = coverage(square), coverage(core), coverage(outer)

random.seed(68)
stars = {(random.randrange(130, 894), random.randrange(130, 894)): random.random() for _ in range(70)}

def mix(c1, c2, t): return tuple(a + (b - a) * t for a, b in zip(c1, c2))

pixels = bytearray(N * N * 4)
SHIFT = 7
for y in range(N):
    t = y / N
    sky = mix((12, 16, 52), (52, 18, 82), t)
    # three copper bars
    for centre, colour in ((300, (40, 200, 255)), (560, (255, 70, 180)), (800, (255, 170, 40))):
        d = abs(y - centre) / 40
        if d < 1: sky = mix(sky, colour, (math.cos(d * math.pi) + 1) / 2 * 0.6)
    hue = (y - 222) / 560                      # the rainbow down the letters
    rainbow = tuple(v * 255 for v in colorsys.hsv_to_rgb(min(max(hue, 0), 0.83), 0.9, 1))
    for x in range(N):
        i = y * N + x
        a_sq = sq[i] / 4
        if a_sq == 0: continue
        c = sky
        if (x, y) in stars:
            c = mix(c, (255, 255, 255), 0.5 + 0.5 * stars[(x, y)])
        # the letters' shadow
        j = (y - 12) * N + (x - 9)
        if 0 <= j < N * N and ou[j]: c = mix(c, (4, 4, 16), ou[j] / 4 * 0.6)
        # the bevel: lit where the core is below and right, dark where it is above and left
        if ou[i]:
            lit = 0
            k = (y + SHIFT) * N + x + SHIFT
            if k < N * N and co[k]: lit += 1
            k = (y - SHIFT) * N + x - SHIFT
            if k >= 0 and co[k]: lit -= 1
            v = 0.55 + 0.35 * lit - 0.25 * t
            bevel = mix((14, 36, 130), (160, 220, 255), max(0, min(1, v)))
            c = mix(c, bevel, ou[i] / 4)
        if co[i]:
            c = mix(c, rainbow, co[i] / 4)
        # a soft light over the top half
        if y < 512: c = mix(c, (255, 255, 255), 0.06 * (1 - y / 512))
        p = i * 4
        pixels[p:p + 4] = bytes((int(c[0]), int(c[1]), int(c[2]), int(a_sq * 255)))

def write_png(path, w, h, rgba):
    raw = b''.join(b'\0' + bytes(rgba[y * w * 4:(y + 1) * w * 4]) for y in range(h))
    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data) & 0xFFFFFFFF)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

write_png('icon.png', N, N, pixels)
print('icon.png written')
