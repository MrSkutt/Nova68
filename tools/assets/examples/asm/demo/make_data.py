# Makes the demo's data from font.png (320 × 200, 16 colours, 32 × 25 characters), or the
# font given: python3 tools/assets/examples/asm/demo/make_data.py nova_font.png for the one drawn by make_font.py.
#   font.bin   64 characters, ASCII 32–95, 32 × 25 bytes each; the font's colours 1–7
#              become palette colours 17–23 (23 is the red that gets the rainbow)
#   tables.i   the palette, a sine table, the rainbow, the sky and the raster bars
import os; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', '..', 'HD', 'examples', 'asm', 'demo'))  # writes beside its data, in HD/examples/asm/demo
import colorsys, math, struct, sys, zlib

def read_png(path):
    d = open(path, 'rb').read()
    p, idat = 8, b''
    while p < len(d):
        n = struct.unpack('>I', d[p:p + 4])[0]
        kind, body = d[p + 4:p + 8], d[p + 8:p + 8 + n]
        p += 12 + n
        if kind == b'IHDR': w, h, bits, ctype = struct.unpack('>IIBB', body[:10])
        elif kind == b'PLTE': pal = [tuple(body[i:i + 3]) for i in range(0, n, 3)]
        elif kind == b'IDAT': idat += body
    assert ctype == 3 and bits == 4, 'expects a 16-colour PNG'
    raw, stride = zlib.decompress(idat), w // 2
    rows, prev, i = [], bytearray(stride), 0
    for y in range(h):
        f, line = raw[i], bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - 1] if x else 0
            b, c = prev[x], prev[x - 1] if x else 0
            if f == 1: line[x] = (line[x] + a) & 255
            elif f == 2: line[x] = (line[x] + b) & 255
            elif f == 3: line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                pp = a + b - c
                pa, pb, pc = abs(pp - a), abs(pp - b), abs(pp - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        prev = line
        rows.append([v for x in range(stride) for v in (line[x] >> 4, line[x] & 15)])
    return pal, rows

pal, px = read_png(sys.argv[1] if len(sys.argv) > 1 else 'font.png')
CW, CH = 32, 25
# Where each character is in the picture: (row, column) of its cell
cells = {chr(ord('A') + i): (i // 10, i % 10) for i in range(26)}
cells.update({'!': (2, 6), '?': (2, 7), ':': (2, 8), ';': (2, 9)})
cells.update({str(i): (3, i) for i in range(10)})
cells.update({'(': (4, 1), ')': (4, 2), '.': (4, 5), "'": (4, 6), '"': (4, 9), ',': (5, 0), '-': (5, 1)})
cells.update({'%': (4, 0), '$': (4, 3), '&': (4, 4), '@': (4, 7), '#': (4, 8)})   # the pictures
font = bytearray(64 * CW * CH)
for ch, (r, c) in cells.items():
    g = (ord(ch) - 32) * CW * CH
    for y in range(CH):
        for x in range(CW):
            v = px[r * CH + y][c * CW + x]
            font[g + y * CW + x] = 16 + v if v else 0
open('font.bin', 'wb').write(font)

def argb(r, g, b): return '$FF%02X%02X%02X' % (int(r), int(g), int(b))
def table(name, values, per=8):
    out = [f'{name}:']
    for i in range(0, len(values), per):
        out.append('        dc.l    ' + ','.join(values[i:i + per]))
    return '\n'.join(out)

H = 240
lines = ['; Made by make_data.py', '']
lines.append(table('font_palette', [argb(*pal[i]) for i in range(1, 8)]))
lines.append('\nsine:          ; sin(i · 2π / 256) · 127')
for i in range(0, 256, 16):
    lines.append('        dc.w    ' + ','.join(str(round(math.sin((i + k) * math.pi / 128) * 127)) for k in range(16)))
lines.append(table('\nrainbow', [argb(*[v * 255 for v in colorsys.hsv_to_rgb(i / 256, 1, 1)]) for i in range(256)]))
# The sky: night blue at the top, a purple glow towards the bottom
sky = []
for y in range(H):
    t = y / (H - 1)
    sky.append(argb(4 + 40 * t ** 2, 6 + 10 * t, 30 + 40 * t))
lines.append(table('\nsky', sky))
# Three raster bars, 15 lines each, brightest in the middle
bars = []
for (r, g, b) in [(255, 60, 40), (60, 255, 90), (70, 120, 255)]:
    for y in range(15):
        k = math.sin((y + 0.5) / 15 * math.pi) ** 1.5
        bars.append(argb(r * k, g * k, b * k))
lines.append(table('\nbars', bars, 15))
open('tables.i', 'w').write('\n'.join(lines) + '\n')
print('font.bin and tables.i written')
