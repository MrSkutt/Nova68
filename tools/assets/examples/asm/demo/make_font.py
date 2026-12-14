# Draws nova_font.png, a font of our own for the demo: 320 × 200, 16 colours, characters of 32 × 25 in the
# layout make_data.py reads. Each character is lines on a 7 × 7 grid, drawn with a square
# brush: a red core (colour 7, which gets the rainbow) inside a blue bevel (colours 1–6,
# light towards the top left, dark towards the bottom right).
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'demo'))  # writes beside its data, in HD/examples/asm/demo
import math, struct, zlib

CW, CH = 32, 25
RED = 7

def ring(points):
    return points + [points[0]]

O = [(1, 0), (5, 0), (6, 1), (6, 5), (5, 6), (1, 6), (0, 5), (0, 1), (1, 0)]
P = [(0, 6), (0, 0), (5, 0), (6, 1), (6, 2), (5, 3), (0, 3)]
def star():
    pts = []
    for i in range(10):
        r = 3.3 if i % 2 == 0 else 1.4
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((3 + r * math.cos(a), 3.3 + r * math.sin(a)))
    return [ring(pts)]

GLYPHS = {
    'A': [[(0, 6), (0, 2), (2, 0), (4, 0), (6, 2), (6, 6)], [(0, 3.5), (6, 3.5)]],
    'B': [[(0, 0), (5, 0), (6, 1), (6, 2), (5, 3), (0, 3)], [(5, 3), (6, 4), (6, 5), (5, 6), (0, 6), (0, 0)]],
    'C': [[(6, 0), (1, 0), (0, 1), (0, 5), (1, 6), (6, 6)]],
    'D': [[(0, 0), (4, 0), (6, 2), (6, 4), (4, 6), (0, 6), (0, 0)]],
    'E': [[(6, 0), (0, 0), (0, 6), (6, 6)], [(0, 3), (4, 3)]],
    'F': [[(6, 0), (0, 0), (0, 6)], [(0, 3), (4, 3)]],
    'G': [[(6, 0), (1, 0), (0, 1), (0, 5), (1, 6), (6, 6), (6, 3), (3, 3)]],
    'H': [[(0, 0), (0, 6)], [(6, 0), (6, 6)], [(0, 3), (6, 3)]],
    'I': [[(3, 0), (3, 6)], [(1, 0), (5, 0)], [(1, 6), (5, 6)]],
    'J': [[(6, 0), (6, 5), (5, 6), (1, 6), (0, 5), (0, 4)]],
    'K': [[(0, 0), (0, 6)], [(6, 0), (3, 3), (0, 3)], [(3, 3), (6, 6)]],
    'L': [[(0, 0), (0, 6), (6, 6)]],
    'M': [[(0, 6), (0, 0), (3, 3), (6, 0), (6, 6)]],
    'N': [[(0, 6), (0, 0), (6, 6), (6, 0)]],
    'O': [O],
    'P': [P],
    'Q': [O, [(4, 4), (6, 6)]],
    'R': [P, [(3, 3), (6, 6)]],
    'S': [[(6, 0), (1, 0), (0, 1), (0, 2), (1, 3), (5, 3), (6, 4), (6, 5), (5, 6), (0, 6)]],
    'T': [[(0, 0), (6, 0)], [(3, 0), (3, 6)]],
    'U': [[(0, 0), (0, 5), (1, 6), (5, 6), (6, 5), (6, 0)]],
    'V': [[(0, 0), (0, 3), (3, 6), (6, 3), (6, 0)]],
    'W': [[(0, 0), (0, 6), (3, 3), (6, 6), (6, 0)]],
    'X': [[(0, 0), (6, 6)], [(6, 0), (0, 6)]],
    'Y': [[(0, 0), (3, 3), (6, 0)], [(3, 3), (3, 6)]],
    'Z': [[(0, 0), (6, 0), (0, 6), (6, 6)]],
    '0': [O, [(5, 1), (1, 5)]],
    '1': [[(1, 1), (3, 0), (3, 6)], [(1, 6), (5, 6)]],
    '2': [[(0, 1), (1, 0), (5, 0), (6, 1), (6, 2), (0, 6), (6, 6)]],
    '3': [[(0, 0), (5, 0), (6, 1), (6, 2), (5, 3), (2, 3)], [(5, 3), (6, 4), (6, 5), (5, 6), (0, 6)]],
    '4': [[(5, 6), (5, 0), (0, 4), (6, 4)]],
    '5': [[(6, 0), (0, 0), (0, 3), (5, 3), (6, 4), (6, 5), (5, 6), (0, 6)]],
    '6': [[(6, 0), (1, 0), (0, 1), (0, 5), (1, 6), (5, 6), (6, 5), (6, 4), (5, 3), (0, 3)]],
    '7': [[(0, 0), (6, 0), (2, 6)]],
    '8': [ring([(1, 0), (5, 0), (6, 1), (6, 2), (5, 3), (1, 3), (0, 2), (0, 1)]),
          ring([(1, 3), (5, 3), (6, 4), (6, 5), (5, 6), (1, 6), (0, 5), (0, 4)])],
    '9': [[(6, 3), (1, 3), (0, 2), (0, 1), (1, 0), (5, 0), (6, 1), (6, 5), (5, 6), (0, 6)]],
    '!': [[(3, 0), (3, 3.8)], [(3, 6)]],
    '?': [[(0, 1), (1, 0), (5, 0), (6, 1), (6, 2), (3, 4)], [(3, 6)]],
    ':': [[(3, 1.5)], [(3, 5)]],
    ';': [[(3, 1.5)], [(3, 5), (2, 6.3)]],
    '(': [[(4, 0), (2, 2), (2, 4), (4, 6)]],
    ')': [[(2, 0), (4, 2), (4, 4), (2, 6)]],
    '.': [[(3, 6)]],
    "'": [[(3, 0), (3, 1.3)]],
    '"': [[(2, 0), (2, 1.3)], [(4, 0), (4, 1.3)]],
    ',': [[(3, 5), (2, 6.3)]],
    '-': [[(1, 3), (5, 3)]],
    '@': star(),                                                                # a star
    '#': [[(3, 6), (0, 3), (0, 1), (1, 0), (2, 0), (3, 1), (4, 0), (5, 0), (6, 1), (6, 3), (3, 6)]],  # a heart
    '$': [ring([(3, 0), (6, 3), (3, 6), (0, 3)]), [(3, 2), (3, 4)]],           # a diamond
    '%': [[(4.5, 5), (4.5, 0), (6, 1.5)], [(2.5, 5), (4.5, 5)]],                # a note
    '&': [[(4, 0), (1, 3.5), (5, 2.5), (2, 6)]],                                # lightning
}

# Where each character goes: the same cells as make_data.py reads
CELLS = {chr(ord('A') + i): (i // 10, i % 10) for i in range(26)}
CELLS.update({'!': (2, 6), '?': (2, 7), ':': (2, 8), ';': (2, 9)})
CELLS.update({str(i): (3, i) for i in range(10)})
CELLS.update({'(': (4, 1), ')': (4, 2), '.': (4, 5), "'": (4, 6), '"': (4, 9), ',': (5, 0), '-': (5, 1)})
CELLS.update({'%': (4, 0), '$': (4, 3), '&': (4, 4), '@': (4, 7), '#': (4, 8)})

def to_px(x, y): return 4 + x * 4.0, 4 + y * 2.8

def brush(lines, radius):
    """The pixels of the cell within `radius` (square brush) of the lines."""
    on = set()
    for line in lines:
        pts = [to_px(*p) for p in line]
        if len(pts) == 1: pts = pts * 2
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            steps = max(1, int(max(abs(x1 - x0), abs(y1 - y0)) * 4))
            for s in range(steps + 1):
                cx, cy = x0 + (x1 - x0) * s / steps, y0 + (y1 - y0) * s / steps
                for py in range(int(cy - radius), int(cy + radius) + 2):
                    for px in range(int(cx - radius), int(cx + radius) + 2):
                        if abs(px + 0.5 - cx) <= radius and abs(py + 0.5 - cy) <= radius and 0 <= px < CW and 0 <= py < CH:
                            on.add((px, py))
    return on

def glyph(lines):
    core = brush(lines, 2.0)
    rim = brush(lines, 4.0) - core
    pix = [[0] * CW for _ in range(CH)]
    for (x, y) in core:
        pix[y][x] = RED
    for (x, y) in rim:
        # Which way the core is: a rim above or left of it catches the light
        light = 0
        for dx, dy in ((0, 1), (0, 2), (1, 0), (2, 0), (1, 1)):
            if (x + dx, y + dy) in core: light += 1
        for dx, dy in ((0, -1), (0, -2), (-1, 0), (-2, 0), (-1, -1)):
            if (x + dx, y + dy) in core: light -= 1
        shade = 3.5 - light * 0.9 + (y / CH - 0.5) * 2.2
        pix[y][x] = max(1, min(6, round(shade)))
    return pix

W, H = 320, 200
img = [[0] * W for _ in range(H)]
for ch, (r, c) in CELLS.items():
    g = glyph(GLYPHS[ch])
    for y in range(CH):
        for x in range(CW):
            if g[y][x]: img[r * CH + y][c * CW + x] = g[y][x]

PALETTE = [(0, 0, 0), (200, 240, 255), (150, 205, 250), (105, 165, 230), (70, 125, 200), (40, 85, 160),
           (20, 50, 115), (255, 0, 0)] + [(0, 0, 0)] * 8

def chunk(kind, data):
    return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data) & 0xFFFFFFFF)
raw = b''.join(b'\0' + bytes((row[x] << 4) | row[x + 1] for x in range(0, W, 2)) for row in img)
png = (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W, H, 4, 3, 0, 0, 0))
       + chunk(b'PLTE', bytes(v for c in PALETTE for v in c)) + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))
open('nova_font.png', 'wb').write(png)
print('nova_font.png written (python3 tools/assets/examples/asm/demo/make_data.py nova_font.png puts it in the demos)')
