# Draws the pictures of the manual's chapter Make It Your Own (docs/manual/13-make-it-your-own.md) in
# HD/examples/basic/firstgame: another ship, a shot, a saucer, the cliffs' tiles, and the map of the cliffs.
#   python3 tools/assets/examples/basic/firstgame/make_graphics.py
import json, os, random, struct, zlib
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), *['..'] * 5, 'HD', 'examples', 'basic', 'firstgame'))

def png(path, w, h, px):
    raw = b''.join(b'\0' + bytes(v for x in range(w) for v in px[y * w + x]) for y in range(h))
    def chunk(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
                          + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

CLEAR = (0, 0, 0, 0)
def c(hexcode):
    v = int(hexcode, 16)
    return (v >> 16, (v >> 8) & 255, v & 255, 255)

def sheet(path, frames, colours):
    """frames: each a list of strings, a letter a colour (' ' see-through), side by side in the picture."""
    h, w = len(frames[0]), len(frames[0][0])
    px = [CLEAR] * (w * len(frames) * h)
    for f, rows in enumerate(frames):
        assert len(rows) == h, (path, f, len(rows))
        for y, row in enumerate(rows):
            assert len(row) == w, (path, f, y, row)
            for x, ch in enumerate(row):
                if ch != ' ': px[y * w * len(frames) + f * w + x] = colours[ch]
    png(path, w * len(frames), h, px)

# ── A ship of one's own: a broad green one with two engines ──────────────────────
ship = [
    "       gg       ",
    "      gGGg      ",
    "      gccg      ",
    "     gGcCGg     ",
    "     gGCCGg     ",
    "  y  gGGGGg  y  ",
    "  g gGGddGGg g  ",
    "  ggGGGddGGGgg  ",
    " gGGGDGddGDGGGg ",
    "gGGDDGGddGGDDGGg",
    "gDD  DGddGD  DDg",
    "gD   DDDDDD   Dg",
    "      m  m      ",
]
fire = [["     oy  yo     ", "     o    o     ", "                "],
        ["     yy  yy     ", "     oo  oo     ", "     e    e     "]]
sheet('myship_W16_H16_B2.png', [ship + f for f in fire],
      {'g': c('C8FF9A'), 'G': c('5FCB4E'), 'D': c('2C7A3C'), 'd': c('F2E6B0'), 'c': c('BFF4FF'), 'C': c('3AA0E8'),
       'm': c('6A7388'), 'y': c('FFF2A0'), 'o': c('FFA733'), 'e': c('E8532A')})

# ── The shot ─────────────────────────────────────────────────────────────────────
sheet('shot_W4_H8_B1.png', [[" ww ", "wyyw", "wyyw", "yyyy", "yooy", " oo ", " oo ", " e  "]],
      {'w': c('FFFFFF'), 'y': c('FFF27A'), 'o': c('FFA733'), 'e': c('E8532A')})

# ── The saucer: its lamps go round ───────────────────────────────────────────────
def saucer(f):
    a, b = 'yr' if f == 0 else 'ry'
    return [
        "                ",
        "                ",
        "      cccc      ",
        "     cwCCCc     ",
        "     cCCCCc     ",
        "    cCCCCCCc    ",
        "   llllllllll   ",
        "  lLLLLLLLLLLl  ",
        f"lL{a}{a}L{b}{b}LL{a}{a}L{b}{b}Ll",
        "lLLLLLLLLLLLLLLl",
        " dDDDDDDDDDDDDd ",
        "   dDDDDDDDDd   ",
        "      dDDd      ",
        "                ",
        "                ",
        "                "]
sheet('saucer_W16_H16_B2.png', [saucer(0), saucer(1)],
      {'c': c('9FF0FF'), 'w': c('FFFFFF'), 'C': c('3AA0E8'), 'l': c('F0D8FF'), 'L': c('B07AE0'), 'd': c('7A48B0'), 'D': c('553084'),
       'y': c('FFF27A'), 'r': c('FF5A5A')})

# ── The cliffs: eight tiles of 16 × 16 in a row ──────────────────────────────────
#   0 rock   1 rock with a crystal   2 a left cliff's edge   3 it widens downwards   4 it narrows downwards
#                                    5 a right cliff's edge  6 it widens downwards   7 it narrows downwards
ROCK = [c('2A2440'), c('352D52'), c('423866'), c('524682')]
EDGE, LIT, GEM = c('8C7CC8'), c('6A5CA6'), [c('E8FFFF'), c('5FE3FF'), c('2A86C8')]
rnd = random.Random(68)
grain = [[rnd.choice([0, 1, 1, 1, 2]) for _ in range(16)] for _ in range(16)]
for _ in range(9):                                          # stones: a light top, a dark foot (they go round the tile's edge)
    x, y, w = rnd.randrange(16), rnd.randrange(16), rnd.randrange(3, 6)
    for i in range(w):
        grain[y][(x + i) % 16] = 3
        grain[(y + 1) % 16][(x + i) % 16] = 2
        grain[(y + 2) % 16][(x + i) % 16] = 0
ragged = [11, 12, 12, 13, 13, 12, 11, 11, 10, 11, 12, 13, 13, 12, 11, 11]                   # how far out the edge goes

def tile(n):
    def width(y):                                           # how many pixels of rock from the left, on this row
        if n in (0, 1): return 16
        if n in (2, 5): return ragged[y]
        w = ragged[y] * (y + 1) // 16 if n in (3, 6) else ragged[y] * (16 - y) // 16
        return max(0, w)
    rows = []
    for y in range(16):
        w, row = width(y), []
        for x in range(16):
            if x >= w: row.append(CLEAR)
            elif w < 16 and x == w - 1: row.append(EDGE)
            elif w < 16 and x == w - 2: row.append(LIT)
            else: row.append(ROCK[grain[y][x]])
        rows.append(row)
    if n == 1:
        for y, line in enumerate(["   w  ", "  wc  ", "  wcC ", " wwcC ", " wccC ", " wcCC ", "  cC  "], 5):
            for x, ch in enumerate(line, 5):
                if ch != ' ': rows[y][x] = GEM['wcC'.index(ch)]
    return [r[::-1] for r in rows] if n >= 5 else rows

tiles = [tile(n) for n in range(8)]
png('cliffs_tiles.png', 128, 16, [tiles[x // 16][y][x % 16] for y in range(16) for x in range(128)])

# ── The map: 20 × 32 tiles, a cliff at each side, one tile wide or two ───────────
W, H = 20, 32
cells = [[-1] * W for _ in range(H)]
def side(outer, inner, edge, wide):
    """wide: the rows (first, last) where the cliff is two tiles wide."""
    for y in range(H): cells[y][outer] = edge
    for first, last in wide:
        for y in range(first, last + 1):
            cells[y][outer] = 0
            cells[y][inner] = edge + 1 if y == first else edge + 2 if y == last else edge
side(0, 1, 2, [(2, 6), (13, 20), (26, 29)])
side(19, 18, 5, [(7, 11), (17, 22), (25, 30)])
for x, y in [(0, 4), (0, 17), (19, 9), (19, 20), (19, 28)]: cells[y][x] = 1
json.dump({"Width": W, "Height": H, "Data": [t for row in cells for t in row], "Tileset": "cliffs_tiles.png", "TileSize": 16}, open('cliffs.amosmap', 'w'))
